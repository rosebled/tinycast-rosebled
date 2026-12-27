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
                WidgetCardMenuItem(title: String(localized: "Open")) { [core] in
                    core.raycastExtensions.manager.widgets?.perform(placementID: id, itemID: nil)
                },
                WidgetCardMenuItem(title: String(localized: "Refresh Widget")) { [core] in
                    core.raycastExtensions.manager.widgets?.refresh(placementID: id)
                },
                WidgetCardMenuItem(title: String(localized: "Configure Widget…")) { [core] in
                    Self.showSettings(.extensions, core: core)
                },
            ]
        } else if placement.source.builtInWidget == .nowPlaying {
            items.append(
                WidgetCardMenuItem(title: String(localized: "Configure Widget…")) { [core] in
                    Self.showSettings(.widgets, core: core)
                })
        }
        items += [
            .separator,
            WidgetCardMenuItem(
                title: String(localized: "Make Larger"),
                isEnabled: WidgetRowLayout.larger(spans, index: index) != nil
            ) { [row] in row.larger(id) },
            WidgetCardMenuItem(
                title: String(localized: "Make Smaller"),
                isEnabled: WidgetRowLayout.smaller(spans, index: index) != nil
            ) { [row] in row.smaller(id) },
            WidgetCardMenuItem(title: String(localized: "Move Left"), isEnabled: left != nil) { [row] in
                if let left { row.move(id, by: left) }
            },
            WidgetCardMenuItem(title: String(localized: "Move Right"), isEnabled: right != nil) { [row] in
                if let right { row.move(id, by: right) }
            },
            .separator,
            WidgetCardMenuItem(title: String(localized: "Remove Widget")) { [row] in row.remove(id) },
            WidgetCardMenuItem(title: String(localized: "Hide All Widgets")) { [row] in row.setHidden(true) },
            WidgetCardMenuItem(title: String(localized: "Manage Widgets…")) { [core] in
                core.widgetManager.show()
            },
        ]
        return items
    }

    private static func showSettings(_ tab: SettingsTab, core: AppCore) {
        if core.paletteCoordinator.isVisible { core.paletteCoordinator.hidePalette(restoreFocus: false) }
        core.settingsCoordinator.showSettings(tab: tab)
    }
}
