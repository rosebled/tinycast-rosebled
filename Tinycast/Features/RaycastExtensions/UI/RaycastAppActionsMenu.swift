import SwiftUI

extension AppActionsMenu {
    /// The ⌘K rows only a Raycast command offers; the launcher menu stays upstream's.
    static func raycastItems(for app: AppEntry, core: AppCore) -> [PopoverMenuItem] {
        guard app.kind == .raycastExtensionCommand else { return [] }
        let manager = core.raycastExtensions.manager
        let coordinator = core.raycastExtensions.coordinator
        var items: [PopoverMenuItem] = []
        if manager.isBackgroundSchedulable(for: app) {
            let enabled = manager.isBackgroundEnabled(for: app)
            items.append(
                PopoverMenuItem(
                    title: enabled
                        ? String(localized: "Disable Background Refresh")
                        : String(localized: "Enable Background Refresh"),
                    systemImage: enabled ? "pause.circle" : "play.circle", startsSection: true
                ) {
                    manager.toggleBackgroundRefresh(for: app)
                })
            if enabled {
                items.append(
                    PopoverMenuItem(
                        title: String(localized: "Refresh Now"), systemImage: "arrow.clockwise"
                    ) {
                        manager.refreshNow(app)
                    })
            }
        }
        items.append(
            PopoverMenuItem(
                title: String(localized: "Configure Extension"), systemImage: "slider.horizontal.3",
                startsSection: true
            ) {
                coordinator.showExtensionSettings(for: app)
            })
        items.append(
            PopoverMenuItem(
                title: String(localized: "Uninstall Extension"), systemImage: "trash",
                isDestructive: true
            ) {
                coordinator.confirmUninstall(app)
            })
        return items
    }
}
