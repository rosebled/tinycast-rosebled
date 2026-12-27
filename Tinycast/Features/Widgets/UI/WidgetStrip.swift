import SwiftUI

/// The launcher's widget row: one line of cards above root search, sized by the row's spans.
struct WidgetStrip: View {
    /// In the compact panel the search row's own bottom padding is the gap above the cards.
    var compact = false

    @Environment(\.metrics) private var metrics
    @Environment(WidgetRowStore.self) private var row
    @Environment(PaletteState.self) private var palette
    @Environment(RaycastExtensionManager.self) private var extensions
    @Environment(AppCore.self) private var core

    /// The card height: the strip owns the row's geometry, whatever draws inside a card.
    static func cardHeight(metrics: InterfaceMetrics) -> CGFloat {
        metrics.scaled(Style.cardHeight)
    }

    /// What the compact window grows by, so the search row sits centred above the cards.
    static func height(metrics: InterfaceMetrics) -> CGFloat {
        cardHeight(metrics: metrics) + metrics.scaled(Style.inset)
    }

    /// The one rule the window's height and the strip both read: root search, nothing typed.
    static func shows(_ core: AppCore) -> Bool {
        let row = core.widgetRow
        guard !row.isHidden, core.palette.mode == .launcher else { return false }
        // Any character, a space included, takes the row away, as upstream's keyboard model expects.
        guard core.palette.query.isEmpty else { return false }
        return !shown(row.placements, extensionsEnabled: core.raycastExtensions.manager.isEnabled).isEmpty
    }

    /// Extension cards step aside while Extensions is off; built-in cards never depend on it.
    static func shown(_ placements: [WidgetPlacement], extensionsEnabled: Bool) -> [WidgetPlacement] {
        placements.filter { $0.source.builtInWidget != nil || extensionsEnabled }
    }

    var body: some View {
        let placements = Self.shown(row.placements, extensionsEnabled: extensions.isEnabled)
        // Only the expanded launcher's row takes the keyboard's selection.
        let selected = compact ? nil : WidgetRowKeyboard(core: core).highlighted
        let key = VisibilityKey(
            isVisible: palette.isVisible, placements: placements.map(\.id),
            hasManager: extensions.widgets != nil)
        HStack(spacing: metrics.scaled(Style.gap)) {
            ForEach(placements) { placement in
                WidgetCardView(id: placement.id, source: placement.source, span: placement.span)
                    .widgetSelection(placement.id == selected)
                    .frame(width: Self.width(of: placement.span, count: placements.count, metrics: metrics))
                    .widgetCardMenu { [core] in WidgetCardMenuBuilder(core: core).items(for: placement) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .top)
        .padding(.horizontal, metrics.scaled(Style.inset))
        .padding(.top, compact ? 0 : metrics.scaled(Style.inset))
        .padding(.bottom, metrics.scaled(Style.inset))
        .frame(height: ownHeight, alignment: .top)
        // Keyed on the appearance and the row: a summoned strip arms the schedule every time.
        .task(id: key) {
            guard key.isVisible, extensions.widgets != nil else { return }
            extensions.widgets?.setVisible(true)
        }
        .modifier(UpstreamWidgetFlightFeed(placements: placements))
    }

    private var ownHeight: CGFloat {
        Self.height(metrics: metrics) + (compact ? 0 : metrics.scaled(Style.inset))
    }

    /// One twelve-column grid across the panel, gaps taken out before the shares are cut.
    static func width(of span: Int, count: Int, metrics: InterfaceMetrics) -> CGFloat {
        let available = metrics.size.panelWidth - metrics.scaled(Style.inset) * 2
        let gaps = metrics.scaled(Style.gap) * CGFloat(max(count - 1, 0))
        return (available - gaps) * CGFloat(span) / CGFloat(WidgetRowLayout.columns)
    }

    /// The gap between cards, for a surface laying out the same row.
    static func gap(metrics: InterfaceMetrics) -> CGFloat { metrics.scaled(Style.gap) }

    /// The row's side inset inside the panel.
    static func inset(metrics: InterfaceMetrics) -> CGFloat { metrics.scaled(Style.inset) }

    /// Everything that must re-arm the schedule: showing the palette, and the row the manager runs.
    private struct VisibilityKey: Hashable {
        let isVisible: Bool
        let placements: [UUID]
        let hasManager: Bool
    }

    private enum Style {
        static let cardHeight: CGFloat = 64
        static let inset: CGFloat = 8
        static let gap: CGFloat = 8
    }
}
