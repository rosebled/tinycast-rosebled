import AppKit
import CalculatorEngine

/// Upstream's cards in this fork's row (`BuiltInWidget.launcherWidget`): their pages, Return and
/// ⌘K actions, read from upstream's services on `WidgetCoordinator` at the row's own spans.
/// Upstream's coordinator acts only on cards in its own layout, which this fork keeps empty, so the
/// row's cards are run from here instead.
@MainActor
struct UpstreamWidgetCards {
    let core: AppCore

    private var widgets: WidgetCoordinator { core.widgets }
    private var feed: UpstreamWidgetFeed { core.widgetFeed.upstream }

    /// The span the row draws a card at; nil while the row does not show it.
    func rowSpan(_ kind: LauncherWidget) -> Int? {
        let row = core.widgetRow
        guard !row.isHidden else { return nil }
        return row.placements.first { $0.source.builtInWidget?.launcherWidget == kind }?.span
    }

    // MARK: - Pages

    /// Upstream's `capacity(_:count:)`, for a card drawn at `span`.
    static func capacity(_ kind: LauncherWidget, span: Int, count: Int) -> Int {
        let columns = max(1, span / 3)
        switch kind {
        case .aiUsage: return count > 4 ? columns * 2 : min(4, span / 2)
        case .notes, .chatSessions: return columns * 2
        case .worldClocks: return columns * 3
        default: return 1
        }
    }

    /// The items a card at `span` shows. The row's own card pages as upstream's does; a preview at
    /// another width (the manager's gallery) shows the first page that fits its own span.
    func visible<T>(_ items: [T], for kind: LauncherWidget, span: Int) -> ArraySlice<T> {
        let size = Self.capacity(kind, span: span, count: items.count)
        guard span == rowSpan(kind) else { return items.prefix(size) }
        let start = pageIndex(kind, count: min(4, (items.count + size - 1) / size)) * size
        return items.dropFirst(start).prefix(size)
    }

    func pageCount(_ kind: LauncherWidget) -> Int {
        guard widgets.setup(for: kind) == nil else { return 1 }
        let count: Int
        switch kind {
        case .worldClocks: count = widgets.layout.zones.count
        case .chatSessions: count = widgets.layout.hideTitles ? 0 : widgets.chats.count
        case .aiUsage: count = widgets.usage.count
        default: return 1
        }
        let perPage = Self.capacity(kind, span: rowSpan(kind) ?? 3, count: count)
        return min(4, max(1, (count + perPage - 1) / perPage))
    }

    func page(_ kind: LauncherWidget, by delta: Int) {
        let count = pageCount(kind)
        guard count > 1 else { return }
        feed.pages[kind] = (pageIndex(kind, count: count) + delta + count) % count
    }

    /// A card leaving the row forgets its page, as upstream's does when it leaves upstream's layout.
    func retainPages() {
        let kept = feed.pages.filter { rowSpan($0.key) != nil }
        if kept != feed.pages { feed.pages = kept }
    }

    private func pageIndex(_ kind: LauncherWidget, count: Int) -> Int {
        min(feed.pages[kind] ?? 0, max(0, count - 1))
    }

    // MARK: - Return

    func primaryTitle(_ kind: LauncherWidget) -> String {
        guard kind == .worldClocks else { return widgets.primaryTitle(kind) }
        guard let zone = firstZone else { return String(localized: "Copy Time") }
        return String(localized: "Copy Time") + " · " + CalcTimeZone.label(for: zone)
    }

    func activate(_ kind: LauncherWidget) {
        guard rowSpan(kind) != nil else { return }
        if let setup = widgets.setup(for: kind) {
            return widgets.showSettings(
                setup.tab, revealing: kind == .flightTracker ? .section(.widgetsFlightTracker) : nil)
        }
        switch kind {
        case .flightTracker: perform(flightAction)
        case .worldClocks:
            if let zone = firstZone { widgets.copyTime(zone) }
        case .aiUsage:
            if widgets.hasUsageProvider { core.planUsageCoordinator.refresh() } else { widgets.showSettings(.ai) }
        case .chatSessions: core.quickAICoordinator.showHistory()
        case .cpu, .memory, .network: widgets.openApp("com.apple.ActivityMonitor")
        default: widgets.activate(kind)
        }
    }

    /// The first city on the card's current page, the one Return copies.
    private var firstZone: TimeZone? {
        visible(widgets.layout.zones, for: .worldClocks, span: rowSpan(.worldClocks) ?? 3).first
            .flatMap(TimeZone.init(identifier:))
    }

    // MARK: - ⌘K

    /// Upstream's own items for the card, up to where its layout edits would begin.
    func actions(_ kind: LauncherWidget) -> [PopoverMenuItem] {
        let source = widgets.menuSource(kind)
        let flightTarget = kind == .flightTracker ? flightAction : nil
        var items: [PopoverMenuItem] = []
        func add(_ title: String, _ symbol: String, shortcut: String? = nil, action: @escaping () -> Void) {
            items.append(
                PopoverMenuItem(title: title, systemImage: symbol, shortcut: shortcut) {
                    // As upstream's: an item built for a card that has since changed does nothing.
                    guard widgets.menuSource(kind) == source, rowSpan(kind) != nil else { return }
                    action()
                })
        }
        add(primaryTitle(kind), kind.symbol, shortcut: "↵") {
            if let flightTarget { perform(flightTarget) } else { activate(kind) }
        }
        guard source.setup == nil else { return items }
        switch kind {
        case .flightTracker:
            if flightTarget != .retry {
                add(String(localized: "Refresh"), "arrow.clockwise") { widgets.refreshFlight() }
            }
            if flightTarget != .settings {
                add(FlightAction.settings.title, "gearshape") { perform(.settings) }
            }
        case .worldClocks:
            for zone in widgets.layout.zones.compactMap(TimeZone.init(identifier:)) {
                add(CalcTimeZone.label(for: zone), "doc.on.doc") { widgets.copyTime(zone) }
            }
        case .chatSessions where !widgets.layout.hideTitles:
            for chat in visible(widgets.chats, for: kind, span: rowSpan(kind) ?? 3) {
                add(chat.displayTitle, "bubble.left") { widgets.showChat(chat.id) }
            }
        case .aiUsage:
            add(SettingsTab.ai.title, "gearshape") { core.planUsageCoordinator.showSettings() }
        default: break
        }
        if pageCount(kind) > 1 {
            add(String(localized: "Previous Page"), "chevron.up", shortcut: "⇧⌘↑") { page(kind, by: -1) }
            add(String(localized: "Next Page"), "chevron.down", shortcut: "⇧⌘↓") { page(kind, by: 1) }
        }
        return items
    }

    // MARK: - Flight Tracker

    /// Upstream's flight action, by what the tracker last found.
    private enum FlightAction {
        case open, retry, settings

        var title: String {
            switch self {
            case .open: String(localized: "Open Flight Tracker")
            case .retry: String(localized: "Retry")
            case .settings: String(localized: "Flight Settings")
            }
        }
    }

    private var flightAction: FlightAction {
        switch widgets.flight?.result {
        case .found: .open
        case .unavailable: .retry
        default: .settings
        }
    }

    private func perform(_ action: FlightAction) {
        switch action {
        case .open:
            if widgets.flight?.result.route != nil { core.paletteCoordinator.navigate(to: .flightDetails) }
        case .retry: widgets.refreshFlight()
        case .settings: widgets.showSettings(revealing: .section(.widgetsFlightTracker))
        }
    }
}
