import Foundation
import Testing

@testable import Tinycast

@MainActor
struct RaycastConsentTests {
    @Test func seedingCopiesTheLegacySwitchOnce() throws {
        let channel = try ScratchDefaults("raycast-consent")
        channel.defaults.set(true, forKey: AppSettingsKey.extensionsEnabled.rawValue)
        let settings = AppSettings(defaults: channel.defaults, domain: channel.name)
        #expect(settings.raycastExtensionsEnabled)

        // The legacy switch moving afterwards never re-copies over the seeded value.
        channel.defaults.set(false, forKey: AppSettingsKey.extensionsEnabled.rawValue)
        let reseeded = AppSettings(defaults: channel.defaults, domain: channel.name)
        #expect(reseeded.raycastExtensionsEnabled)

        // Nor does the seeded switch being turned off invite a second copy.
        reseeded.raycastExtensionsEnabled = false
        channel.defaults.set(true, forKey: AppSettingsKey.extensionsEnabled.rawValue)
        let rescreened = AppSettings(defaults: channel.defaults, domain: channel.name)
        #expect(!rescreened.raycastExtensionsEnabled)
    }

    @Test func aFreshInstallStaysOff() throws {
        let channel = try ScratchDefaults("raycast-fresh")
        let settings = AppSettings(defaults: channel.defaults, domain: channel.name)
        #expect(!settings.raycastExtensionsEnabled)

        channel.defaults.set(true, forKey: AppSettingsKey.extensionsEnabled.rawValue)
        let later = AppSettings(defaults: channel.defaults, domain: channel.name)
        #expect(!later.raycastExtensionsEnabled)
    }

    @Test func raycastHotKeyKeepsTheLegacyDefaultsKey() {
        let entryID = "extension:hello/greet"
        let action = HotKeyAction.raycastExtensionCommand(entryID: entryID)
        #expect(action.defaultsKey == "hotkey.extensionCommand." + entryID)
        #expect(action.entryID == entryID)
        #expect(HotKeyAction(entryID: entryID) == action)
    }

    @Test func boundRaycastHotKeysReadBothIndexKeys() throws {
        let channel = try ScratchDefaults("raycast-bound")
        let entryID = "extension:hello/greet"
        channel.defaults.set([entryID], forKey: "boundExtensionCommandEntryIDs")
        channel.defaults.set(
            [entryID, "extension-command:Native/greet"], forKey: "boundExtensionCommandIDs")
        let manager = HotKeyManager(defaults: channel.defaults, center: FakeHotKeyCenter())
        #expect(manager.boundRaycastExtensionCommandEntryIDs == [entryID])
    }

    @Test func raycastKindKeepsThePersistedRawValue() {
        #expect(AppEntry.Kind.raycastExtensionCommand.rawValue == "extensionCommand")
        #expect(AppEntry.Kind(rawValue: "extensionCommand") == .raycastExtensionCommand)
    }
}
