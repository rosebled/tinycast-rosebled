import SwiftUI

/// The widget row from the keyboard, as upstream's launcher widgets work: ↑ from the first result or
/// compact search selects a card, ← and → move between cards, Return runs the card's action (named in
/// the footer), ⌘K searches its actions, ⇧⌘↑/↓ turn its pages, and ⌘+ / ⌘− resize it. The row is
/// the launcher's flat index 0 (upstream's `.widgets` row); which card is selected lives in
/// `WidgetRowStore.keyboardCard`. Upstream's cards take their title, action and items from
/// `UpstreamWidgetCards`; every card's menu ends with the row's own edits, the ones its right-click
/// menu offers.
@MainActor
struct WidgetRowKeyboard {
    let core: AppCore

    /// The cards flat index 0 holds: the strip's, in order, or none when the strip is not showing.
    static func cards(_ core: AppCore) -> [WidgetPlacement] {
        guard WidgetStrip.shows(core) else { return [] }
        return WidgetStrip.shown(core.widgetRow.placements, extensionsEnabled: core.raycastExtensions.manager.isEnabled)
    }

    var cards: [WidgetPlacement] { Self.cards(core) }

    /// The card ↑, ←/→, Return and ⌘K act on: the one last selected, else the one now in its place,
    /// else the first.
    var selected: WidgetPlacement? {
        Self.selected(in: cards, card: core.widgetRow.keyboardCard, index: core.widgetRow.keyboardIndex)
    }

    static func selected(in cards: [WidgetPlacement], card id: UUID?, index: Int) -> WidgetPlacement? {
        guard !cards.isEmpty else { return nil }
        guard let id else { return cards.first }
        return cards.first { $0.id == id } ?? cards[min(max(index, 0), cards.count - 1)]
    }

    /// The card the expanded strip draws as selected: only while the row holds the selection.
    var highlighted: UUID? {
        let palette = core.palette
        guard palette.mode == .launcher, palette.selection == 0,
            core.paletteCoordinator.presentation == .expanded
        else { return nil }
        return selected?.id
    }

    func move(by delta: Int) {
        let cards = cards
        guard let current = selected, let next = Self.index(after: current.id, in: cards, by: delta) else { return }
        core.widgetRow.keyboardCard = cards[next].id
        core.widgetRow.keyboardIndex = next
    }

    /// ← and → stop at the ends.
    static func index(after id: UUID, in cards: [WidgetPlacement], by delta: Int) -> Int? {
        guard let index = cards.firstIndex(where: { $0.id == id }) else { return nil }
        return min(max(index + delta, 0), cards.count - 1)
    }

    /// Upstream's `WidgetNavigation.card(after:selected:)` for the row's ids: the selected card (the
    /// first while none is) where it now stands, else the card now at its old place.
    static func card(after old: [UUID], in new: [UUID], selected: UUID?) -> (card: UUID?, index: Int) {
        guard let card = selected ?? old.first, !new.isEmpty else { return (nil, 0) }
        if let index = new.firstIndex(of: card) { return (card, index) }
        let index = min(old.firstIndex(of: card) ?? 0, new.count - 1)
        return (new[index], index)
    }

    /// What an open Actions menu was built from: it closes when the card or its row changes.
    struct MenuSource: Equatable {
        let placement: WidgetPlacement
        let row: [WidgetPlacement]
        let upstream: WidgetCoordinator.MenuSource?
        let isPlaying: Bool?
    }

    var menuSource: MenuSource? {
        guard let placement = selected else { return nil }
        return MenuSource(
            placement: placement, row: core.widgetRow.placements,
            upstream: placement.source.builtInWidget?.launcherWidget.map(core.widgets.menuSource),
            isPlaying: placement.source.builtInWidget == .nowPlaying
                ? core.widgetFeed.nowPlaying.track?.isPlaying : nil)
    }

    // MARK: - Return

    /// The footer's primary action for the selected card.
    var primaryTitle: String {
        selected.map(primaryTitle) ?? CommandID.manageWidgets.name
    }

    func primaryTitle(_ placement: WidgetPlacement) -> String {
        switch placement.source {
        case .extensionWidget:
            return String(localized: "Open")
        case .builtIn(let widget):
            if let kind = widget.launcherWidget { return upstream.primaryTitle(kind) }
            switch widget {
            case .schedule:
                return calendarReady ? CommandID.mySchedule.name : SettingsTab.calendar.title
            case .note:
                return core.settings.notesEnabled ? CommandID.showNotes.name : SettingsTab.notes.title
            case .nowPlaying:
                guard let track = core.widgetFeed.nowPlaying.track else { return CommandID.manageWidgets.name }
                return track.isPlaying ? String(localized: "Pause") : String(localized: "Play")
            default:
                return CommandID.manageWidgets.name
            }
        }
    }

    func activate() {
        if let selected { activate(selected) }
    }

    func activate(_ placement: WidgetPlacement) {
        guard cards.contains(where: { $0.id == placement.id }) else { return }
        switch placement.source {
        case .extensionWidget:
            core.raycastExtensions.manager.widgets?.perform(placementID: placement.id, itemID: nil)
        case .builtIn(let widget):
            if let kind = widget.launcherWidget { return upstream.activate(kind) }
            switch widget {
            case .schedule:
                guard calendarReady else { return showSettings(.calendar) }
                core.calendarCoordinator.showSchedule()
            case .note:
                guard core.settings.notesEnabled else { return showSettings(.notes) }
                core.notesCoordinator.show()
            case .nowPlaying where core.widgetFeed.nowPlaying.track != nil:
                core.widgetFeed.nowPlaying.togglePlayPause()
            default:
                core.widgetManager.show()
            }
        }
    }

    // MARK: - ⌘K

    var actions: PopoverMenuContent? {
        selected.map(actions)
    }

    func actions(_ placement: WidgetPlacement) -> PopoverMenuContent {
        var items: [PopoverMenuItem] = []
        let widget = placement.source.builtInWidget
        if let kind = widget?.launcherWidget {
            items += upstream.actions(kind)
        } else {
            items.append(
                PopoverMenuItem(
                    title: primaryTitle(placement), systemImage: widget?.symbol ?? "arrow.up.forward.app",
                    shortcut: "↵"
                ) { activate(placement) })
            if widget == .nowPlaying, core.widgetFeed.nowPlaying.track != nil {
                let store = core.widgetFeed.nowPlaying
                items.append(
                    PopoverMenuItem(title: String(localized: "Previous Track"), systemImage: "backward.fill") {
                        store.previous()
                    })
                items.append(
                    PopoverMenuItem(title: String(localized: "Next Track"), systemImage: "forward.fill") {
                        store.next()
                    })
            }
        }
        // The right-click menu's items, less the Open its primary row already is.
        var startsSection = true
        for item in WidgetCardMenuBuilder(core: core).items(for: placement) {
            guard let action = item.action else {
                startsSection = true
                continue
            }
            if item.title == String(localized: "Open") { continue }
            items.append(
                PopoverMenuItem(
                    title: item.title, systemImage: item.symbol ?? "circle", isEnabled: item.isEnabled,
                    startsSection: startsSection, shortcut: item.shortcut, action: action))
            startsSection = false
        }
        return PopoverMenuContent(header: title(placement), items: items)
    }

    // MARK: - ⇧⌘↑/↓ and ⌘+ / ⌘−

    /// ⇧⌘↑/↓ while the row holds the selection: upstream's cards page through their items; this
    /// fork's Calendar card pages by swiping. False leaves the keys to the rest of the palette.
    func page(by delta: Int, modifiers: EventModifiers) -> Bool {
        guard modifiers.intersection([.command, .control, .shift, .option]) == [.command, .shift],
            core.palette.selection == 0, let selected
        else { return false }
        if let kind = selected.source.builtInWidget?.launcherWidget { upstream.page(kind, by: delta) }
        return true
    }

    /// ⌘+ / ⌘− on a selected card; false leaves the keys to the rest of the palette.
    func resize(by step: Int) -> Bool {
        let palette = core.palette
        guard palette.mode == .launcher, core.paletteCoordinator.presentation == .expanded, !palette.menuOpen,
            !palette.isComposing, palette.selection == 0, let selected
        else { return false }
        if step > 0 { core.widgetRow.larger(selected.id) } else { core.widgetRow.smaller(selected.id) }
        return true
    }

    // MARK: -

    private var upstream: UpstreamWidgetCards { UpstreamWidgetCards(core: core) }

    private func title(_ placement: WidgetPlacement) -> String {
        switch placement.source {
        case .builtIn(let widget): return widget.title
        case .extensionWidget(let extensionName, let widgetName):
            return core.raycastExtensions.manager.extensionNamed(extensionName)?.manifest.widgets
                .first { $0.name == widgetName }?.title ?? widgetName
        }
    }

    private var calendarReady: Bool {
        core.settings.calendarEnabled && core.calendarStore.access == .granted
    }

    private func showSettings(_ tab: SettingsTab) {
        core.paletteCoordinator.hidePalette(restoreFocus: false)
        core.settingsCoordinator.showSettings(tab: tab)
    }
}

/// Upstream's `WidgetNavigation` for this row, which upstream's layout never holds: the row and the
/// meeting card each take a flat index, so the selection stays on its row when either comes or goes.
struct WidgetRowNavigation: Equatable {
    var hasRow: Bool
    var meetingID: String?
    var isPoppedToRoot = false

    init(hasRow: Bool, meetingID: String?, isPoppedToRoot: Bool = false) {
        self.hasRow = hasRow
        self.meetingID = meetingID
        self.isPoppedToRoot = isPoppedToRoot
    }

    /// The launcher's, with nothing typed; nil on any other screen.
    @MainActor init?(_ screen: any PaletteScreen) {
        guard let launcher = screen as? LauncherScreen, launcher.vm.query.isEmpty else { return nil }
        self.init(
            hasRow: launcher.hasWidgets,
            meetingID: launcher.rows.compactMap { row in
                if case .meeting(let meeting) = row { return meeting.id }
                return nil
            }.first,
            isPoppedToRoot: launcher.vm.isPoppedToRoot)
    }

    var firstResult: Int { hasRow ? 1 : 0 }
    var firstEntry: Int { firstResult + (meetingID == nil ? 0 : 1) }

    func selection(after previous: Self, at index: Int, count: Int) -> Int {
        if previous.isPoppedToRoot { return WidgetNavigation.landing(hasWidgets: hasRow, count: count) }
        guard count > 0 else { return 0 }
        if index < previous.firstResult { return 0 }
        if index < previous.firstEntry { return min(firstResult, count - 1) }
        return min(firstEntry + index - previous.firstEntry, count - 1)
    }
}
