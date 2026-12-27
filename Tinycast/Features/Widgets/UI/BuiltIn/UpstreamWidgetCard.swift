import SwiftUI

/// Upstream's cards (`BuiltInWidget.launcherWidget`) drawn as this row draws its own.
struct UpstreamWidgetCard: View {
    let widget: BuiltInWidget
    let span: Int
    let height: CGFloat

    @Environment(WidgetCoordinator.self) private var widgets
    @Environment(AppCore.self) private var core

    /// Upstream's actions and pages for this card, at the row's span.
    private var cards: UpstreamWidgetCards { UpstreamWidgetCards(core: core) }

    var body: some View {
        if let kind = widget.launcherWidget {
            if widgets.setup(for: kind) != nil {
                BuiltInWidgetCard(height: height, onTap: { cards.activate(kind) }) {
                    BuiltInWidgetMessage(
                        title: widget.title, message: "\(widgets.primaryTitle(kind))")
                }
                .accessibilityElement(children: .contain)
                .accessibilityLabel(widget.title)
            } else {
                card(kind)
            }
        } else {
            EmptyView()
        }
    }

    @ViewBuilder
    private func card(_ kind: LauncherWidget) -> some View {
        switch kind {
        case .worldClocks:
            WorldClocksWidgetCard(span: span, height: height)
        case .flightTracker:
            FlightWidgetCard(span: span, height: height)
        case .aiUsage:
            AIUsageWidgetCard(span: span, height: height)
        case .chatSessions:
            ChatSessionsWidgetCard(span: span, height: height)
        case .cpu, .memory, .network:
            SystemGraphWidgetCard(kind: kind, span: span, height: height)
        default:
            BuiltInWidgetCard(height: height) { EmptyView() }
        }
    }
}
