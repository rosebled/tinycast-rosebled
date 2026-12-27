import SwiftUI

/// The launcher's widget row: one line of cards above root search, sized by the row's spans.
struct WidgetStrip: View {
    let chrome: WidgetCardChrome

    @Environment(\.metrics) private var metrics
    @Environment(WidgetRowStore.self) private var row
    @Environment(PaletteState.self) private var palette
    @Environment(RaycastExtensionManager.self) private var extensions

    /// The card height: the strip owns the row's geometry, whatever draws inside a card.
    static func cardHeight(metrics: InterfaceMetrics) -> CGFloat {
        metrics.scaled(Style.cardHeight)
    }

    /// The strip's own height, which the compact window grows by; the cards keep one size.
    static func height(metrics: InterfaceMetrics) -> CGFloat {
        cardHeight(metrics: metrics) + metrics.scaled(Style.inset) * 2
    }

    /// The one rule the window's height and the strip both read: root search, nothing typed.
    static func shows(_ core: AppCore) -> Bool {
        let row = core.widgetRow
        guard !row.isHidden, !row.placements.isEmpty, core.palette.mode == .launcher else {
            return false
        }
        guard core.palette.query.trimmingCharacters(in: .whitespaces).isEmpty else { return false }
        let needsExtensions = row.placements.contains { $0.source.extensionWidget != nil }
        return !needsExtensions || core.raycastExtensions.manager.isEnabled
    }

    var body: some View {
        let placements = row.placements
        let cards = extensions.widgets?.cards ?? []
        let key = VisibilityKey(
            isVisible: palette.isVisible, placements: placements.map(\.id),
            hasManager: extensions.widgets != nil)
        HStack(spacing: metrics.scaled(Style.gap)) {
            ForEach(placements) { placement in
                if let card = cards.first(where: { $0.id == placement.id }) {
                    cardView(card, span: placement.span)
                        .frame(width: width(of: placement, in: placements.count))
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .top)
        .padding(.horizontal, metrics.scaled(Style.inset))
        .padding(.vertical, metrics.scaled(Style.inset))
        .frame(height: Self.height(metrics: metrics), alignment: .top)
        // Keyed on the appearance and the row: a summoned strip arms the schedule every time.
        .task(id: key) {
            guard key.isVisible, extensions.widgets != nil else { return }
            extensions.widgets?.setVisible(true)
        }
    }

    private func cardView(_ card: ExtensionWidgetManager.Card, span: Int) -> some View {
        RaycastExtensionWidgetCard(
            card: card, owner: owner(of: card), span: span,
            height: Self.cardHeight(metrics: metrics), chrome: chrome,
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

    /// One twelve-column grid across the panel, gaps taken out before the shares are cut.
    private func width(of placement: WidgetPlacement, in count: Int) -> CGFloat {
        let available = metrics.size.panelWidth - metrics.scaled(Style.inset) * 2
        let gaps = metrics.scaled(Style.gap) * CGFloat(max(count - 1, 0))
        return (available - gaps) * CGFloat(placement.span) / CGFloat(WidgetRowLayout.columns)
    }

    /// Everything that must re-arm the schedule: showing the palette, and the row the manager runs.
    private struct VisibilityKey: Hashable {
        let isVisible: Bool
        let placements: [UUID]
        let hasManager: Bool
    }

    private enum Style {
        static let cardHeight: CGFloat = 104
        static let inset: CGFloat = 8
        static let gap: CGFloat = 8
    }
}
