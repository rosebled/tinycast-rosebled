import Testing

@testable import Tinycast

/// iCloud Sync's pane shows only in builds that hold the iCloud entitlement; self-signed ones don't.
@MainActor
struct SettingsTabAvailabilityTests {
    @Test func iCloudSyncFollowsTheEntitlement() {
        let entitled = CloudSyncAvailability.isEntitled
        #expect(SettingsTab.iCloudSync.isAvailable == entitled)
        #expect(SettingsSection.general.availableTabs.contains(.iCloudSync) == entitled)
        #expect(SettingsSearchCatalog.availableEntries.contains { $0.tab == .iCloudSync } == entitled)
    }

    @Test func everyOtherPaneStaysAvailable() {
        let others = SettingsTab.allCases.filter { $0 != .iCloudSync }
        #expect(others.allSatisfy { $0.isAvailable })
        #expect(Set(SettingsSection.allCases.flatMap(\.availableTabs)).isSuperset(of: others))
    }

    @Test func searchingForICloudFindsNothingWhenUnavailable() {
        guard !CloudSyncAvailability.isEntitled else { return }
        #expect(!SettingsSearchCatalog.results(for: "icloud").contains { $0.tab == .iCloudSync })
    }
}

/// A link or restored window to a hidden pane opens General, and history never holds the hidden pane.
@MainActor
struct SettingsHiddenPaneNavigationTests {
    @Test func aHiddenPaneOpensGeneral() {
        guard !SettingsTab.iCloudSync.isAvailable else { return }
        #expect(SettingsNavigationState(tab: .iCloudSync).tab == .general)

        let navigation = SettingsNavigationState(tab: .about)
        navigation.select(.iCloudSync, revealing: .section(.iCloudSyncData))
        #expect(navigation.tab == .general)
        #expect(navigation.scrollRequest == nil)
        navigation.goBack()
        #expect(navigation.tab == .about)
        navigation.goForward()
        #expect(navigation.tab == .general)
    }

    @Test func anAvailablePaneIsUnchanged() {
        let navigation = SettingsNavigationState(tab: .about)
        navigation.select(.notes)
        #expect(navigation.tab == .notes)
        #expect(SettingsTab.notes.availableOrGeneral == .notes)
    }
}
