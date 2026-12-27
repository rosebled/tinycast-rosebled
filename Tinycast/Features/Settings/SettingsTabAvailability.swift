import Foundation

/// Panes a build can't use stay out of the sidebar, settings search and navigation. iCloud Sync
/// needs an Apple-issued iCloud entitlement that self-signed builds never have, so they hide its pane.
extension SettingsTab {
    /// Read once: a process's entitlements never change while it runs.
    private static let iCloudSyncEntitled = CloudSyncAvailability.isEntitled

    var isAvailable: Bool {
        self != .iCloudSync || Self.iCloudSyncEntitled
    }

    /// Where a link or restored window to a hidden pane lands instead.
    var availableOrGeneral: SettingsTab { isAvailable ? self : .general }
}

extension SettingsSection {
    var availableTabs: [SettingsTab] { tabs.filter(\.isAvailable) }
}

extension SettingsSearchCatalog {
    /// What Settings search and the launcher's `?` scope offer: `entries` minus unavailable panes.
    static let availableEntries: [SettingsSearchEntry] = entries.filter { $0.tab.isAvailable }
}
