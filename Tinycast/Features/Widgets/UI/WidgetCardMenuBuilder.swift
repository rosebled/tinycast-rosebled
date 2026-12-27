import SwiftUI

/// The card menu's items, Raycast's order: open, refresh, configure, resize, move, remove, hide, manage.
@MainActor
struct WidgetCardMenuBuilder {
    let core: AppCore

    func items(for placement: WidgetPlacement) -> [WidgetCardMenuItem] {
        let row = core.widgetRow
        let spans = row.placements.map(\.span)
        guard let index = row.placements.firstIndex(where: { $0.id == placement.id }) else { return [] }
        let id = placement.id
        var items: [WidgetCardMenuItem] = []
        // Moves step over the cards the strip leaves out (an extension's, with Extensions off).
        let shown = WidgetStrip.shown(row.placements, extensionsEnabled: core.raycastExtensions.manager.isEnabled)
        let position = shown.firstIndex { $0.id == id }
        func step(_ delta: Int) -> Int? {
            guard let position, shown.indices.contains(position + delta),
                let target = row.placements.firstIndex(where: { $0.id == shown[position + delta].id })
            else { return nil }
            return target - index
        }
        let left = step(-1)
        let right = step(1)
        if placement.source.extensionWidget != nil {
            items += [
                WidgetCardMenuItem(title: String(localized: "Open"), symbol: "arrow.up.forward.app") { [core] in
                    core.raycastExtensions.manager.widgets?.perform(placementID: id, itemID: nil)
                },
                WidgetCardMenuItem(title: String(localized: "Refresh Widget"), symbol: "arrow.clockwise") { [core] in
                    core.raycastExtensions.manager.widgets?.refresh(placementID: id)
                },
                WidgetCardMenuItem(title: String(localized: "Configure Widget…"), symbol: "gearshape") { [core] in
                    Self.showSettings(.extensions, core: core)
                },
            ]
        } else if let widget = placement.source.builtInWidget, Self.configurable.contains(widget) {
            items.append(
                WidgetCardMenuItem(title: String(localized: "Configure Widget…"), symbol: "gearshape") { [core] in
                    Self.showSettings(.widgets, core: core)
                })
        }
        items += [
            .separator,
            WidgetCardMenuItem(
                title: String(localized: "Make Larger"),
                isEnabled: WidgetRowLayout.larger(spans, index: index) != nil,
                symbol: "arrow.left.and.right", shortcut: "⌘+"
            ) { [row] in row.larger(id) },
            WidgetCardMenuItem(
                title: String(localized: "Make Smaller"),
                isEnabled: WidgetRowLayout.smaller(spans, index: index) != nil,
                symbol: "arrow.right.and.line.vertical.and.arrow.left", shortcut: "⌘−"
            ) { [row] in row.smaller(id) },
            WidgetCardMenuItem(
                title: String(localized: "Move Left"), isEnabled: left != nil, symbol: "arrow.left"
            ) { [row] in
                if let left { row.move(id, by: left) }
            },
            WidgetCardMenuItem(
                title: String(localized: "Move Right"), isEnabled: right != nil, symbol: "arrow.right"
            ) { [row] in
                if let right { row.move(id, by: right) }
            },
            .separator,
            WidgetCardMenuItem(title: String(localized: "Remove Widget"), symbol: "minus.circle") { [row] in
                row.remove(id)
            },
            WidgetCardMenuItem(title: String(localized: "Hide All Widgets"), symbol: "eye.slash") { [row] in
                row.setHidden(true)
            },
            WidgetCardMenuItem(
                title: String(localized: "Manage Widgets…"), symbol: SettingsTab.widgets.systemImage
            ) { [core] in
                core.widgetManager.show()
            },
        ]
        return items
    }

    /// The built-in cards with something to set in Settings › Widgets.
    private static let configurable: Set<BuiltInWidget> = [.nowPlaying, .worldClocks, .chatSessions]

    private static func showSettings(_ tab: SettingsTab, core: AppCore) {
        if core.paletteCoordinator.isVisible { core.paletteCoordinator.hidePalette(restoreFocus: false) }
        core.settingsCoordinator.showSettings(tab: tab)
    }
}
