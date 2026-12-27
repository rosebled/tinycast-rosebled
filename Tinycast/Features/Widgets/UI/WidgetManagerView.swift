import SwiftUI

/// Manage Widgets, like Raycast's: the search bar with its row on top, every widget below.
struct WidgetManagerView: View {
    let onDone: () -> Void

    @Environment(\.metrics) private var metrics
    @Environment(WidgetRowStore.self) private var row
    @Environment(AppCore.self) private var core

    static func size(metrics: InterfaceMetrics) -> CGSize {
        CGSize(width: metrics.size.panelWidth + Style.margin * 2, height: 720)
    }

    private var isFull: Bool { row.placements.count >= WidgetRowLayout.maximumWidgets }

    var body: some View {
        VStack(spacing: 0) {
            preview
            Divider()
            ScrollView {
                WidgetGallery(isFull: isFull)
                    .padding(Style.margin)
            }
            // A row card dropped anywhere below leaves the row.
            .dropDestination(for: String.self) { items, _ in
                guard case .placement(let id) = items.first.flatMap(WidgetDragPayload.init) else { return false }
                row.remove(id)
                return true
            }
            Divider()
            footer
        }
        .frame(minWidth: Self.size(metrics: metrics).width, minHeight: 480)
    }

    /// The palette as it will look: the search row over the row of cards, reordered by dragging.
    private var preview: some View {
        VStack(spacing: 0) {
            HStack(spacing: metrics.spacing.sm) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(Theme.Colors.textTertiary)
                Text("Search for apps and commands…")
                    .foregroundStyle(Theme.Colors.textTertiary)
                Spacer()
            }
            .font(.system(size: metrics.scaled(17)))
            .padding(.horizontal, metrics.size.headerPadding)
            .frame(height: metrics.size.compactHeight)
            WidgetRowEditor()
        }
        .frame(width: metrics.size.panelWidth)
        .background {
            Color.clear
                .glassEffect(.regular, in: Rectangle())
                .overlay { Theme.Colors.panelScrim }
                .overlay { SpaceTheme.backdrop }
                .clipShape(RoundedRectangle(cornerRadius: metrics.radius.panel, style: .continuous))
        }
        .padding(.horizontal, Style.margin)
        .padding(.top, Style.top)
        .padding(.bottom, Style.margin)
        .frame(maxWidth: .infinity)
    }

    private var footer: some View {
        HStack(spacing: metrics.spacing.md) {
            Button("Find More Widgets in the Store") {
                core.settingsCoordinator.showSettings(tab: .extensions)
            }
            .buttonStyle(.plain)
            .foregroundStyle(Theme.Colors.textSecondary)
            Spacer()
            if isFull {
                Text("Your row is full. Remove a widget to add another.")
                    .foregroundStyle(Theme.Colors.warning)
            }
            Button("Done", action: onDone)
                .keyboardShortcut(.return, modifiers: .command)
        }
        .font(.callout)
        .padding(.horizontal, Style.margin)
        .padding(.vertical, metrics.spacing.md)
    }

    private enum Style {
        static let margin: CGFloat = 24
        /// Clears the window's own title bar, which the content runs under.
        static let top: CGFloat = 44
    }
}

/// The row in the manager: the strip's own geometry, cards dragged in, around and back out.
struct WidgetRowEditor: View {
    @Environment(\.metrics) private var metrics
    @Environment(WidgetRowStore.self) private var row
    @Environment(AppCore.self) private var core
    /// Where a drop would land, 0...count, drawn as a line in that gap.
    @State private var insertion: Int?

    var body: some View {
        // Every card, even one Extensions being off hides from the strip, so it can still be removed.
        let placements = row.placements
        HStack(spacing: WidgetStrip.gap(metrics: metrics)) {
            if placements.isEmpty {
                empty
            }
            ForEach(Array(placements.enumerated()), id: \.element.id) { index, placement in
                WidgetRowEditorCard(placement: placement, index: index)
                    .frame(width: WidgetStrip.width(of: placement.span, count: placements.count, metrics: metrics))
            }
        }
        .padding(.horizontal, WidgetStrip.inset(metrics: metrics))
        .padding(.bottom, WidgetStrip.inset(metrics: metrics))
        .frame(height: WidgetStrip.height(metrics: metrics), alignment: .top)
        .contentShape(.rect)
        .overlay(alignment: .topLeading) { indicator }
        .onDrop(
            of: [.utf8PlainText, .plainText],
            delegate: WidgetRowDropDelegate(
                insertion: $insertion, index: insertionIndex(at:), anchor: anchor(at:), perform: drop))
        .animation(.snappy, value: row.placements)
    }

    /// Left of a card's middle lands before it, right of it after; empty space lands at the end.
    private func insertionIndex(at x: CGFloat) -> Int {
        cardFrames().filter { ($0.lowerBound + $0.upperBound) / 2 < x }.count
    }

    /// Each card's span along the row, in the editor's own coordinates.
    private func cardFrames() -> [ClosedRange<CGFloat>] {
        let count = row.placements.count
        var start = WidgetStrip.inset(metrics: metrics)
        return row.placements.map { placement in
            let width = WidgetStrip.width(of: placement.span, count: count, metrics: metrics)
            defer { start += width + WidgetStrip.gap(metrics: metrics) }
            return start...(start + width)
        }
    }

    @ViewBuilder
    private var indicator: some View {
        let frames = cardFrames()
        if let insertion, !frames.isEmpty {
            let gap = WidgetStrip.gap(metrics: metrics)
            let x =
                insertion < frames.count
                ? frames[insertion].lowerBound - gap / 2 : frames[frames.count - 1].upperBound + gap / 2
            Capsule()
                .fill(Color.accentColor)
                .frame(width: 3, height: WidgetStrip.cardHeight(metrics: metrics))
                .offset(x: x - 1.5)
                .allowsHitTesting(false)
        }
    }

    /// The card after the gap, nil at the end: a row that changes while the drop loads keeps its spot.
    private func anchor(at gap: Int) -> UUID? {
        row.placements.indices.contains(gap) ? row.placements[gap].id : nil
    }

    /// A new widget joins at the line unless the row is full; a card moves there.
    private func drop(_ item: String?, before anchor: UUID?) {
        let position = anchor.flatMap { id in row.placements.firstIndex { $0.id == id } } ?? row.placements.count
        switch item.flatMap(WidgetDragPayload.init) {
        case .widget(let source):
            guard !row.placements.contains(where: { $0.source == source }) else { return }
            core.widgetManager.add(source, at: position)
        case .placement(let id):
            row.move(id, toGap: position)
        case nil:
            break
        }
    }

    private var empty: some View {
        RoundedRectangle(cornerRadius: BuiltInWidgetStyle.radius, style: .continuous)
            .strokeBorder(
                insertion == nil ? Theme.Colors.separator : Color.accentColor,
                style: StrokeStyle(lineWidth: insertion == nil ? 1 : 2, dash: [4, 4]))
            .overlay {
                Text("Drag a widget here from below.")
                    .font(.callout)
                    .foregroundStyle(Theme.Colors.textTertiary)
            }
            .frame(height: WidgetStrip.cardHeight(metrics: metrics))
    }
}

/// Tracks the pointer to place the line, and reads the dragged text once it lands.
private struct WidgetRowDropDelegate: DropDelegate {
    @Binding var insertion: Int?
    let index: (CGFloat) -> Int
    let anchor: (Int) -> UUID?
    let perform: (String?, UUID?) -> Void

    func validateDrop(info: DropInfo) -> Bool {
        info.hasItemsConforming(to: [.utf8PlainText, .plainText])
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        insertion = index(info.location.x)
        return DropProposal(operation: .move)
    }

    func dropExited(info: DropInfo) {
        insertion = nil
    }

    func performDrop(info: DropInfo) -> Bool {
        let anchor = anchor(index(info.location.x))
        insertion = nil
        guard let provider = info.itemProviders(for: [.utf8PlainText, .plainText]).first else { return false }
        _ = provider.loadObject(ofClass: NSString.self) { object, _ in
            let text = (object as? NSString).map(String.init)
            Task { @MainActor in perform(text, anchor) }
        }
        return true
    }
}

/// One card of the row being edited: inert, draggable, with its menu on right-click.
private struct WidgetRowEditorCard: View {
    let placement: WidgetPlacement
    let index: Int

    @Environment(WidgetRowStore.self) private var row

    var body: some View {
        WidgetCardView(id: placement.id, source: placement.source, span: placement.span)
            .allowsHitTesting(false)
            .contentShape(.rect)
            .contextMenu { menuItems }
            .draggable(WidgetDragPayload.placement(placement.id).string)
    }

    @ViewBuilder
    private var menuItems: some View {
        let spans = row.placements.map(\.span)
        Button("Make Larger") { row.larger(placement.id) }
            .disabled(WidgetRowLayout.larger(spans, index: index) == nil)
        Button("Make Smaller") { row.smaller(placement.id) }
            .disabled(WidgetRowLayout.smaller(spans, index: index) == nil)
        Divider()
        Button("Move Left") { row.move(placement.id, by: -1) }
            .disabled(index == 0)
        Button("Move Right") { row.move(placement.id, by: 1) }
            .disabled(index >= row.placements.count - 1)
        Divider()
        Button("Remove Widget") { row.remove(placement.id) }
    }
}

/// Every widget there is, each a live preview, dragged up into the row or added from its menu.
private struct WidgetGallery: View {
    let isFull: Bool

    @Environment(\.metrics) private var metrics
    @Environment(WidgetRowStore.self) private var row
    @Environment(AppCore.self) private var core

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 16, alignment: .top), count: 3)

    var body: some View {
        VStack(alignment: .leading, spacing: metrics.spacing.lg) {
            Label("Add Widgets", systemImage: "rectangle.3.group.fill")
                .font(.title3.weight(.semibold))
            LazyVGrid(columns: columns, alignment: .leading, spacing: 16) {
                ForEach(BuiltInWidget.allCases) { widget in
                    tile(
                        source: .builtIn(widget), id: row.placements.first { $0.source == .builtIn(widget) }?.id,
                        title: widget.title
                    ) {
                        Image(systemName: widget.symbol)
                            .foregroundStyle(Theme.Colors.textSecondary)
                    }
                }
                ForEach(core.widgetManager.extensionWidgets, id: \.id) { entry in
                    tile(source: entry.source, id: entry.id, title: entry.widget.title) {
                        ExtensionIconView(
                            resolved: entry.owner.iconPath.map { ExtensionImage.Resolved(source: .file($0)) },
                            size: 14)
                    }
                }
            }
            if !core.raycastExtensions.manager.isEnabled {
                Text("Turn on Extensions to add widgets from extensions.")
                    .font(.callout)
                    .foregroundStyle(Theme.Colors.textTertiary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// In the row, a tile drags as that card, so dropping it up top moves it rather than adding it.
    private func tile(
        source: WidgetSource, id: UUID?, title: String, @ViewBuilder icon: () -> some View
    ) -> some View {
        let placement = row.placements.first { $0.source == source }
        let canAdd = placement == nil && !isFull
        return VStack(alignment: .leading, spacing: metrics.spacing.xs) {
            HStack(spacing: metrics.spacing.xs) {
                icon().frame(width: 14, height: 14)
                Text(title)
                    .lineLimit(1)
                    .foregroundStyle(Theme.Colors.textSecondary)
            }
            .font(.caption.weight(.medium))
            WidgetCardView(id: id ?? UUID(), source: source, span: 4)
                .allowsHitTesting(false)
                .overlay {
                    RoundedRectangle(cornerRadius: BuiltInWidgetStyle.radius, style: .continuous)
                        .strokeBorder(Theme.Colors.success.opacity(0.7), lineWidth: placement != nil ? 1.5 : 0)
                }
        }
        .contentShape(.rect)
        .opacity(placement == nil && isFull ? 0.55 : 1)
        .contextMenu {
            if let placement {
                Button("Remove from Row") { row.remove(placement.id) }
            } else {
                Button("Add to Row") { core.widgetManager.add(source) }
                    .disabled(!canAdd)
            }
        }
        .draggable(
            placement.map { WidgetDragPayload.placement($0.id) }?.string ?? WidgetDragPayload.widget(source).string)
    }
}
