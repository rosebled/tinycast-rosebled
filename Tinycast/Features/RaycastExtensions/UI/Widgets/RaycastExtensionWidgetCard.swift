import SwiftUI

/// One extension widget drawn at a row width: a fixed-height card, whatever the template.
struct RaycastExtensionWidgetCard: View {
    /// The extension behind a card, for the states that name it rather than draw a frame.
    struct Owner: Equatable {
        let title: String
        let iconPath: String?
        let assetsPath: String?
    }

    let card: ExtensionWidgetManager.Card
    var owner: Owner?
    let span: Int
    /// Row geometry comes in from the strip: the extension card draws it, never decides it.
    let height: CGFloat
    var onCard: () -> Void = {}
    var onItem: (String) -> Void = { _ in }
    var onMedia: (ExtensionWidgetManager.Activation) -> Void = { _ in }

    @Environment(\.metrics) private var metrics
    @State private var page = 0

    var body: some View {
        HStack(spacing: metrics.scaled(ExtensionWidgetStyle.gap)) {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            if pages > 1 {
                WidgetPager(pages: pages, page: $page)
            }
        }
        .padding(metrics.scaled(ExtensionWidgetStyle.padding))
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .background { surface }
        .contentShape(shape)
        .onTapGesture { if let content = card.content, content.hasCardAction != false { onCard() } }
        .environment(\.extensionWidgetActionableItems, card.content?.actionableItemIDs.map(Set.init))
        .onChange(of: pages) {
            page = min(page, max(pages - 1, 0))
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(owner?.title ?? card.widgetName)
    }

    private var shape: some InsettableShape {
        RoundedRectangle(
            cornerRadius: metrics.scaled(ExtensionWidgetStyle.radius), style: .continuous)
    }

    private var surface: some View {
        // Glass past the card on every side, so its own rim is clipped away and the hairline is the edge.
        Color.clear.glassEffect(SpaceTheme.tinted(.regular), in: Rectangle())
            .padding(-metrics.scaled(ExtensionWidgetStyle.glassBleed))
            .clipShape(shape)
            .overlay { shape.strokeBorder(ExtensionWidgetStyle.rim, lineWidth: ExtensionWidgetStyle.rimWidth) }
    }

    private var pages: Int {
        guard let widget = card.content else { return 1 }
        return ExtensionWidgetPaging.pages(of: widget, span: span)
    }

    private var assetsPath: String? { owner?.assetsPath }

    // MARK: - States

    @ViewBuilder
    private var content: some View {
        if let widget = card.content {
            if let empty = widget.emptyState {
                message(empty.title, detail: empty.subtitle)
            } else {
                template(widget)
            }
        } else if card.needsSetup {
            message(owner?.title ?? card.extensionName, detail: String(localized: "Set Up Extension"))
        } else if let error = card.error {
            message(owner?.title ?? card.extensionName, detail: error)
        } else {
            placeholder
        }
    }

    @ViewBuilder
    private func template(_ widget: ExtensionWidgetContent) -> some View {
        switch widget.template {
        case .list:
            if let list = widget.list {
                ExtensionWidgetListCard(
                    list: list, span: span, page: page, assetsPath: assetsPath, onItem: onItem)
            }
        case .stats:
            ExtensionWidgetStatsCard(
                stats: widget.stats ?? [], span: span, page: page, onItem: onItem)
        case .gauges:
            if let gauges = widget.gauges {
                ExtensionWidgetGaugesCard(gauges: gauges, span: span, page: page, onItem: onItem)
            }
        case .charts:
            ExtensionWidgetChartsCard(
                charts: widget.charts ?? [], span: span, page: page, onItem: onItem)
        case .media:
            if let media = widget.media {
                ExtensionWidgetMediaCard(media: media, assetsPath: assetsPath, onMedia: onMedia)
            }
        case .timer:
            if let timer = widget.timer {
                ExtensionWidgetTimerCard(timer: timer)
            }
        case .status:
            if let status = widget.status {
                ExtensionWidgetStatusCard(status: status)
            }
        }
    }

    /// An extension's own icon over its name, then one line: what went wrong, or what to set up.
    private func message(_ title: String, detail: String?) -> some View {
        VStack(alignment: .leading, spacing: metrics.scaled(ExtensionWidgetStyle.messageSpacing)) {
            HStack(spacing: metrics.scaled(ExtensionWidgetStyle.gap)) {
                ExtensionIconView(
                    resolved: owner?.iconPath.map { ExtensionImage.Resolved(source: .file($0)) },
                    size: metrics.scaled(ExtensionWidgetStyle.messageIcon))
                Text(title)
                    .font(.system(size: metrics.scaled(ExtensionWidgetStyle.title), weight: .semibold))
                    .lineLimit(1)
            }
            if let detail {
                Text(detail)
                    .font(.system(size: metrics.scaled(ExtensionWidgetStyle.caption)))
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private var placeholder: some View {
        VStack(alignment: .leading, spacing: metrics.scaled(ExtensionWidgetStyle.gap)) {
            RoundedRectangle(cornerRadius: metrics.scaled(3), style: .continuous)
                .fill(Theme.Colors.textPrimary.opacity(0.10))
                .frame(width: metrics.scaled(56), height: metrics.scaled(14))
            RoundedRectangle(cornerRadius: metrics.scaled(3), style: .continuous)
                .fill(Theme.Colors.textPrimary.opacity(0.06))
                .frame(width: metrics.scaled(92), height: metrics.scaled(8))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .accessibilityHidden(true)
    }
}

/// How many items one card page holds at a given width: Raycast scales a page with the span.
enum ExtensionWidgetPaging {
    static func columns(span: Int) -> Int {
        switch span {
        case 12...: 4
        case 9..<12: 3
        case 6..<9: 2
        default: 1
        }
    }

    static func listSize(_ layout: ExtensionWidgetContent.List.Layout, span: Int) -> Int {
        layout == .tiles ? columns(span: span) : min(3, columns(span: span))
    }

    /// Stats and gauges share the row of cells, so they share the count.
    static func rowSize(span: Int) -> Int { columns(span: span) }

    static func chartSize(span: Int) -> Int { span >= 9 ? 2 : 1 }

    /// An item count as pages: at most four, and one page when everything fits.
    static func pages(count: Int, perPage: Int) -> Int {
        guard perPage > 0, count > perPage else { return 1 }
        return min(4, (count + perPage - 1) / perPage)
    }

    static func pages(of widget: ExtensionWidgetContent, span: Int) -> Int {
        pages(count: itemCount(of: widget), perPage: size(of: widget, span: span))
    }

    static func size(of widget: ExtensionWidgetContent, span: Int) -> Int {
        switch widget.template {
        case .list:
            listSize(widget.list?.layout ?? .tiles, span: span)
        case .stats, .gauges: rowSize(span: span)
        case .charts: chartSize(span: span)
        case .media, .timer, .status: 1
        }
    }

    static func slice<Item>(_ items: [Item], perPage: Int, page: Int) -> ArraySlice<Item> {
        guard perPage > 0 else { return items[...] }
        let start = min(page * perPage, items.count)
        return items[start..<min(start + perPage, items.count)]
    }

    private static func itemCount(of widget: ExtensionWidgetContent) -> Int {
        switch widget.template {
        case .list: widget.list?.items.count ?? 0
        case .stats: widget.stats?.count ?? 0
        case .gauges: widget.gauges?.items.count ?? 0
        case .charts: widget.charts?.count ?? 0
        case .media, .timer, .status: 1
        }
    }
}

/// Small vertical dots on the trailing edge: one per page, the current one inked.
private struct WidgetPager: View {
    let pages: Int
    @Binding var page: Int

    var body: some View {
        VStack(spacing: Theme.Spacing.xxs) {
            ForEach(0..<pages, id: \.self) { index in
                Circle()
                    .fill(index == page ? Theme.Colors.textSecondary : Theme.Colors.textTertiary)
                    .frame(width: 3, height: 3)
                    .frame(width: 9, height: 9)
                    .contentShape(.circle)
                    .onTapGesture { page = index }
            }
        }
        .accessibilityHidden(true)
    }
}

/// Card colours and type the extension surface owns; `Theme` stays the token source.
enum ExtensionWidgetStyle {
    static let padding: CGFloat = 14
    /// Concentric with the panel's 26 across the strip's 8-point inset.
    static let radius: CGFloat = 18
    /// The hairline macOS draws round the palette's window, traced round each card as well.
    static var rim: Color { Theme.Colors.ramp(dark: 0.12, light: 0.5) }
    static let rimWidth: CGFloat = 1
    static let glassBleed: CGFloat = 4
    static let gap: CGFloat = 8
    static let messageSpacing: CGFloat = 4
    static let messageIcon: CGFloat = 18
    static let artwork: CGFloat = 48
    static let title: CGFloat = 13
    static let caption: CGFloat = 11
    static let hero: CGFloat = 24
    static let status: CGFloat = 17
    static let bar: CGFloat = 3
    static let mediaButton: CGFloat = 26
    static let mediaControl: CGFloat = 18

    static var track: Color { Theme.Colors.ramp(dark: 0.10, light: 0.09) }
    static var tile: Color { Theme.Colors.ramp(dark: 0.045, light: 0.035) }
    /// The media button is white on the dark card, so its light branch inverts to stay visible.
    static var buttonFill: Color {
        Theme.Colors.adaptive(dark: .srgbInk(1, alpha: 1), light: .srgbInk(0.12, alpha: 1))
    }
    static var buttonInk: Color {
        Theme.Colors.adaptive(dark: .srgbInk(0, alpha: 0.9), light: .srgbInk(1, alpha: 1))
    }
}
