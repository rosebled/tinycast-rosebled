import AppKit
import SwiftUI

/// A day's rows two at a time under a still header: one swipe or wheel notch over it turns one
/// page, and dots on the trailing edge count the pages, as Raycast's calendar card does.
struct ScheduleRowPager<RowView: View>: View {
    let pages: [[ScheduleAgenda.Row]]
    let row: (ScheduleAgenda.Row) -> RowView

    @Environment(\.metrics) private var metrics
    @State private var model = ScheduleRowPagerModel()

    var body: some View {
        let current = min(model.page, max(pages.count - 1, 0))
        HStack(alignment: .center, spacing: metrics.scaled(6)) {
            ZStack(alignment: .topLeading) {
                if pages.indices.contains(current) {
                    VStack(alignment: .leading, spacing: metrics.scaled(1)) {
                        ForEach(pages[current]) { row($0) }
                    }
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                    .id(current)
                    .transition(.push(from: model.forward ? .bottom : .top))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .clipped()
            if pages.count > 1 {
                dots(current: current)
            }
        }
        .contentShape(Rectangle())
        .onHover { inside in
            model.setHovering(inside, pageCount: pages.count)
        }
        .onChange(of: pages.count) { _, count in model.pageCount = count }
        .onDisappear { model.setHovering(false, pageCount: pages.count) }
    }

    private func dots(current: Int) -> some View {
        VStack(spacing: metrics.scaled(BuiltInWidgetStyle.pageDotGap)) {
            ForEach(pages.indices, id: \.self) { index in
                Circle()
                    .fill(index == current ? Theme.Colors.textSecondary : BuiltInWidgetStyle.rim)
                    .frame(
                        width: metrics.scaled(BuiltInWidgetStyle.pageDot),
                        height: metrics.scaled(BuiltInWidgetStyle.pageDot))
            }
        }
        // The rows themselves stay readable to VoiceOver; the dots only echo the page.
        .accessibilityHidden(true)
    }
}

/// Owns the scroll monitor while the pointer is over a pager with more than one page, and eats
/// those events so the list under the strip does not scroll along.
@MainActor
@Observable
final class ScheduleRowPagerModel {
    private(set) var page = 0
    private(set) var forward = true
    @ObservationIgnored var pageCount = 0
    @ObservationIgnored private var gesture = PageFlipGesture()
    @ObservationIgnored private var monitor: Any?

    private static let flip = Animation.easeInOut(duration: 0.22)

    func setHovering(_ hovering: Bool, pageCount: Int) {
        self.pageCount = pageCount
        if hovering, pageCount > 1 {
            guard monitor == nil else { return }
            gesture = PageFlipGesture()
            monitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
                // NSEvent is not Sendable, so only its plain values cross into the actor.
                let flip = PageFlipGesture.Event(
                    deltaY: event.scrollingDeltaY, began: event.phase.contains(.began),
                    isSwipe: !event.phase.isEmpty, isMomentum: !event.momentumPhase.isEmpty,
                    time: event.timestamp)
                let consumed = MainActor.assumeIsolated { self?.handle(flip) ?? false }
                return consumed ? nil : event
            }
        } else if let monitor {
            NSEvent.removeMonitor(monitor)
            self.monitor = nil
        }
    }

    /// Always consumes: the pointer is over the pager, so the scroll is the pager's.
    private func handle(_ event: PageFlipGesture.Event) -> Bool {
        let step = gesture.step(for: event)
        let target = min(max(page + step, 0), pageCount - 1)
        if step != 0, target != page {
            forward = step > 0
            withAnimation(Self.flip) { page = target }
        }
        return true
    }
}
