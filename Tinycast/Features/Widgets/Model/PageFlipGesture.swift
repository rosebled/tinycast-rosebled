import Foundation

/// Turns scroll-wheel events into single page steps: one per trackpad swipe, one per wheel notch.
/// A trackpad's momentum tail never counts, so a hard swipe still moves exactly one page.
struct PageFlipGesture: Sendable {
    /// One scroll event, as AppKit reports it, in plain values.
    struct Event: Sendable {
        /// Positive scrolls the content down (back), negative up (forward), as `scrollingDeltaY`.
        let deltaY: Double
        /// The swipe's fingers just touched down (`phase == .began`).
        let began: Bool
        /// The event belongs to a trackpad swipe (`phase` is not empty).
        let isSwipe: Bool
        /// The event is momentum after the fingers lifted (`momentumPhase` is not empty).
        let isMomentum: Bool
        let time: TimeInterval
    }

    /// How far a swipe travels before it turns the page.
    static let swipeThreshold: Double = 14
    /// A wheel spun fast sends many notches; this many seconds between steps keeps it to one page.
    static let wheelInterval: TimeInterval = 0.3

    private var travel: Double = 0
    private var flippedThisSwipe = false
    private var lastWheelStep: TimeInterval = -.infinity

    /// The step this event takes: 1 forward, -1 back, 0 none.
    mutating func step(for event: Event) -> Int {
        if event.isMomentum { return 0 }
        if event.isSwipe {
            if event.began {
                travel = 0
                flippedThisSwipe = false
            }
            guard !flippedThisSwipe else { return 0 }
            travel += event.deltaY
            guard abs(travel) >= Self.swipeThreshold else { return 0 }
            flippedThisSwipe = true
            return travel < 0 ? 1 : -1
        }
        guard event.deltaY != 0, event.time - lastWheelStep >= Self.wheelInterval else { return 0 }
        lastWheelStep = event.time
        return event.deltaY < 0 ? 1 : -1
    }
}
