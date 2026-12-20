import Foundation
import Testing

@testable import Tinycast

struct PageFlipGestureTests {
    @Test func aSwipeTurnsOnePageHoweverFarItGoes() {
        var gesture = PageFlipGesture()
        let steps = [
            swipe(-4, began: true), swipe(-8), swipe(-10), swipe(-30), swipe(-30),
            momentum(-40), momentum(-20),
        ].map { gesture.step(for: $0) }
        #expect(steps.reduce(0, +) == 1)
    }

    @Test func aSwipeUpGoesBack() {
        var gesture = PageFlipGesture()
        let steps = [swipe(6, began: true), swipe(10)].map { gesture.step(for: $0) }
        #expect(steps == [0, -1])
    }

    @Test func aShortSwipeTurnsNothing() {
        var gesture = PageFlipGesture()
        #expect([swipe(-5, began: true), swipe(-5)].map { gesture.step(for: $0) } == [0, 0])
    }

    @Test func eachNewSwipeTurnsAgain() {
        var gesture = PageFlipGesture()
        let first = [swipe(-20, began: true), swipe(-20)].map { gesture.step(for: $0) }
        let second = [swipe(-20, began: true), swipe(-20)].map { gesture.step(for: $0) }
        #expect(first == [1, 0])
        #expect(second == [1, 0])
    }

    @Test func aFastWheelTurnsOnePageAtATime() {
        var gesture = PageFlipGesture()
        let steps = [0.0, 0.05, 0.1, 0.35].map { gesture.step(for: wheel(-1, at: $0)) }
        #expect(steps == [1, 0, 0, 1])
        #expect(gesture.step(for: wheel(2, at: 0.7)) == -1)
    }

    private func swipe(_ delta: Double, began: Bool = false) -> PageFlipGesture.Event {
        .init(deltaY: delta, began: began, isSwipe: true, isMomentum: false, time: 0)
    }

    private func momentum(_ delta: Double) -> PageFlipGesture.Event {
        .init(deltaY: delta, began: false, isSwipe: false, isMomentum: true, time: 0)
    }

    private func wheel(_ delta: Double, at time: TimeInterval) -> PageFlipGesture.Event {
        .init(deltaY: delta, began: false, isSwipe: false, isMomentum: false, time: time)
    }
}
