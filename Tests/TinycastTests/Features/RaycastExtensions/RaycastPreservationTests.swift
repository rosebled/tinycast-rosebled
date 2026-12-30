import Foundation
import Testing

@testable import Tinycast

/// An import may move preferences, never the runtime's own state: the extensions themselves, their
/// stored data, ranking and favorites stay as they were, and no import switches the runtime on.
struct RaycastPreservationTests {
    @Test func extensionsShowInLauncherRoundTripsThroughABackup() throws {
        var backup = SettingsBackup()
        backup.settings = SettingsBackup.SettingsData(extensionsShowInLauncher: false)
        let decoded = try JSONDecoder().decode(SettingsBackup.self, from: backup.encoded())
        #expect(decoded.settings?.extensionsShowInLauncher == false)
        #expect(SettingsBackupCoverage.mirrored["extensionsShowInLauncher"] == .extensionsShowInLauncher)

        var shown = SettingsBackup()
        shown.settings = SettingsBackup.SettingsData(extensionsShowInLauncher: true)
        let reshown = try JSONDecoder().decode(SettingsBackup.self, from: shown.encoded())
        #expect(reshown.settings?.extensionsShowInLauncher == true)
    }

    @Test func aBackupCarriesNoConsentForEitherHost() throws {
        var backup = SettingsBackup()
        backup.settings = SettingsBackup.SettingsData(extensionsShowInLauncher: true)
        let text = try #require(String(data: backup.encoded(), encoding: .utf8))
        #expect(!text.contains("raycastExtensionsEnabled"))
        #expect(!text.contains("\"extensionsEnabled\""))
        #expect(SettingsBackupCoverage.deliberatelyExcluded[
            AppSettingsKey.raycastExtensionsEnabled.rawValue] != nil)
        #expect(SettingsBackupCoverage.deliberatelyExcluded[
            AppSettingsKey.extensionPackageManager.rawValue] != nil)
        #expect(SettingsBackupCoverage.deliberatelyExcluded[
            AppSettingsKey.extensionCustomSearchPaths.rawValue] != nil)

        // A crafted backup asking for consent decodes past it and writes none of it back.
        let crafted = Data(
            #"{"settings":{"raycastExtensionsEnabled":true,"extensionsEnabled":true}}"#.utf8)
        let decoded = try JSONDecoder().decode(SettingsBackup.self, from: crafted)
        let rewritten = try #require(String(data: decoded.encoded(), encoding: .utf8))
        #expect(!rewritten.contains("raycastExtensionsEnabled"))
        #expect(!rewritten.contains("\"extensionsEnabled\""))
    }

    @Test func settingsFileCarriesShowInLauncherButNoConsent() throws {
        #expect(SettingsFileKey(rawValue: "extensions.showInLauncher") == .extensionsShowInLauncher)
        #expect(SettingsFileKey(rawValue: "extensions.raycastExtensionsEnabled") == nil)
        #expect(SettingsFileKey(rawValue: "extensions.enabled") == nil)
        #expect(SettingsFileKey.allCases.allSatisfy { !$0.rawValue.contains("raycastExtensionsEnabled") })
        #expect(BackupExclusion.allCases.contains(.extensions))
    }

    /// Through the repository's own apply, not just its parser: the bound key lands, no consent does.
    @MainActor @Test func aSettingsFileImportAppliesShowInLauncherButNoConsent() throws {
        let preferences = try ScratchDefaults("raycast-preservation-import")
        let settings = AppSettings(defaults: preferences.defaults, domain: preferences.name)
        #expect(settings.extensionsShowInLauncher)
        #expect(!settings.raycastExtensionsEnabled && !settings.extensionsEnabled)

        let scratch = try ScratchDirectory("raycast-preservation-import")
        let file = scratch.url.appending(path: "config/settings.json")
        try FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        let text =
            #"{"extensions":{"showInLauncher":false,"raycastExtensionsEnabled":true,"enabled":true}}"#
        try Data(text.utf8).write(to: file, options: .atomic)
        let bindings = [
            SettingsFileBinding(.extensionsShowInLauncher, settings, \.extensionsShowInLauncher)
        ]
        let repository = SettingsFileRepository(fileURL: file, bindings: bindings)
        repository.start(importing: true)

        #expect(!settings.extensionsShowInLauncher)
        #expect(!settings.raycastExtensionsEnabled && !settings.extensionsEnabled)
        #expect(!preferences.defaults.bool(forKey: AppSettingsKey.raycastExtensionsEnabled.rawValue))
    }

    @Test func decodingImportsLeavesExtensionStateOnDiskUntouched() throws {
        let scratch = try ScratchDirectory("raycast-preservation")
        let installed = scratch.url.appending(path: "extensions/demo/package.json")
        let stored = scratch.url.appending(path: "extension-data/demo/state.json")
        let ranking = scratch.url.appending(path: "launcher-ranking.json")
        let favorites = scratch.url.appending(path: "favorites.json")
        for file in [installed, stored, ranking, favorites] {
            try FileManager.default.createDirectory(
                at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data("sentinel".utf8).write(to: file)
        }

        let backup = Data(
            #"{"settings":{"extensionsShowInLauncher":false,"raycastExtensionsEnabled":true}}"#.utf8)
        _ = try JSONDecoder().decode(SettingsBackup.self, from: backup)
        let settingsText = #"{"extensions":{"showInLauncher":false,"raycastExtensionsEnabled":true}}"#
        let parsed = try SettingsFileFormat.parse(Data(settingsText.utf8))
        #expect(parsed.values[.extensionsShowInLauncher] == false)

        for file in [installed, stored, ranking, favorites] {
            #expect(try String(contentsOf: file, encoding: .utf8) == "sentinel")
        }
    }
}
