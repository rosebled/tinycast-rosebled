import SwiftUI

/// One card of the row at the strip's height, so the strip and the manager draw the same thing.
struct WidgetCardView: View {
    let id: UUID
    let source: WidgetSource
    let span: Int

    @Environment(\.metrics) private var metrics
    @Environment(RaycastExtensionManager.self) private var extensions

    var body: some View {
        switch source {
        case .builtIn(let widget):
            builtInCard(widget)
        case .extensionWidget:
            if let card = extensions.widgets?.cards.first(where: { $0.id == id }) {
                extensionCard(card)
            } else if !extensions.isEnabled, let names = source.extensionWidget {
                BuiltInWidgetCard(height: height) {
                    BuiltInWidgetMessage(title: names.widgetName, message: "Turn on Extensions to show this widget.")
                }
            } else {
                BuiltInWidgetCard(height: height) { EmptyView() }
            }
        }
    }

    private var height: CGFloat { WidgetStrip.cardHeight(metrics: metrics) }

    @ViewBuilder
    private func builtInCard(_ widget: BuiltInWidget) -> some View {
        switch widget {
        case .schedule:
            ScheduleWidgetCard(span: span, height: height)
        case .note:
            NoteWidgetCard(height: height)
        case .currency:
            CurrencyWidgetCard(height: height)
        case .weather:
            WeatherWidgetCard(span: span, height: height)
        case .nowPlaying:
            NowPlayingWidgetCard(span: span, height: height)
        case .worldClocks, .flightTracker, .aiUsage, .chatSessions, .cpu, .memory, .network:
            UpstreamWidgetCard(widget: widget, span: span, height: height)
        }
    }

    private func extensionCard(_ card: ExtensionWidgetManager.Card) -> some View {
        RaycastExtensionWidgetCard(
            card: card, owner: owner(of: card), span: span, height: height,
            onCard: {
                extensions.widgets?.perform(placementID: card.id, itemID: nil)
            },
            onItem: { itemID in
                extensions.widgets?.perform(placementID: card.id, itemID: itemID)
            },
            onMedia: { activation in
                extensions.widgets?.perform(placementID: card.id, activation: activation)
            })
    }

    private func owner(of card: ExtensionWidgetManager.Card) -> RaycastExtensionWidgetCard.Owner? {
        guard let installed = extensions.extensionNamed(card.extensionName) else { return nil }
        return RaycastExtensionWidgetCard.Owner(
            title: installed.title, iconPath: installed.iconPath,
            assetsPath: installed.assetsPath)
    }
}
