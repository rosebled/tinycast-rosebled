import Foundation
import Testing

@testable import Tinycast

@MainActor
struct ExtensionWidgetManagerTests {
    @Test func aRowPushedBeforeTheScanKeepsEveryFrame() throws {
        let scratch = try ScratchDirectory("widget-manager-row-first")
        let (manager, store) = try Self.manager(in: scratch)
        let placement = ExtensionWidgetManager.Placement(
            id: UUID(), extensionName: "spotify-player", widgetName: "now-playing")
        Self.record(placement.id, in: store)

        manager.setPlacements([placement])
        #expect(store.snapshot(for: placement.id) != nil)
        #expect(manager.cards.count == 1)
    }

    @Test func aScanBeforeTheRowKeepsEveryFrame() throws {
        let scratch = try ScratchDirectory("widget-manager-scan-first")
        let (manager, store) = try Self.manager(in: scratch)
        let placement = ExtensionWidgetManager.Placement(
            id: UUID(), extensionName: "spotify-player", widgetName: "now-playing")
        Self.record(placement.id, in: store)

        manager.synchronize([try Self.installed(in: scratch)])
        #expect(store.snapshot(for: placement.id) != nil)
        #expect(manager.cards.isEmpty)
    }

    @Test func anEmptyInstallAfterBothDropsTheDeadCards() throws {
        let scratch = try ScratchDirectory("widget-manager-prune")
        let (manager, store) = try Self.manager(in: scratch)
        let placement = ExtensionWidgetManager.Placement(
            id: UUID(), extensionName: "spotify-player", widgetName: "now-playing")
        Self.record(placement.id, in: store)
        var dropped: Set<UUID> = []
        manager.onDropPlacements = { dropped.formUnion($0) }

        manager.setPlacements([placement])
        manager.synchronize([])

        #expect(dropped == [placement.id])
        #expect(manager.cards.isEmpty)
        #expect(store.snapshot(for: placement.id) == nil)
    }

    @Test func aKnownWidgetKeepsItsCard() throws {
        let scratch = try ScratchDirectory("widget-manager-kept")
        let (manager, _) = try Self.manager(in: scratch)
        let placement = ExtensionWidgetManager.Placement(
            id: UUID(), extensionName: "spotify-player", widgetName: "now-playing")
        var dropped: Set<UUID> = []
        manager.onDropPlacements = { dropped.formUnion($0) }

        manager.synchronize([try Self.installed(in: scratch)])
        manager.setPlacements([placement])

        #expect(dropped.isEmpty)
        #expect(manager.cards.count == 1)
    }

    @Test func hidingTheRowBlocksEveryRunWhilePaused() throws {
        let scratch = try ScratchDirectory("widget-manager-paused")
        let (manager, store) = try Self.manager(in: scratch)
        let placement = ExtensionWidgetManager.Placement(
            id: UUID(), extensionName: "spotify-player", widgetName: "now-playing")
        manager.synchronize([try Self.installed(in: scratch)])
        manager.setPlacements([placement])

        manager.setPaused(true)
        manager.perform(placementID: placement.id, itemID: nil)
        #expect(store.snapshot(for: placement.id) == nil)

        manager.setPaused(false)
        manager.perform(placementID: placement.id, itemID: nil)
        #expect(store.snapshot(for: placement.id)?.error != nil)
    }

    private static func manager(
        in scratch: ScratchDirectory
    ) throws -> (ExtensionWidgetManager, ExtensionWidgetStore) {
        let store = ExtensionWidgetStore(
            fileURL: scratch.url.appending(path: "extension-widgets.json"))
        let manager = ExtensionWidgetManager(
            storage: ExtensionStorage(directory: scratch.url.appending(path: "storage")),
            store: store, supportDirectory: scratch.url,
            makeExecution: { _, _, _ in nil }, onError: { _, _, _ in })
        return (manager, store)
    }

    private static func record(_ id: UUID, in store: ExtensionWidgetStore) {
        store.record(
            content: nil, error: nil, digest: "build-1",
            now: Date(timeIntervalSince1970: 1_700_000_000), for: id)
    }

    private static func installed(in scratch: ScratchDirectory) throws -> InstalledExtension {
        let directory = scratch.url.appending(path: "spotify-player", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(
            at: directory.appending(path: "widgets", directoryHint: .isDirectory),
            withIntermediateDirectories: true)
        try manifest.write(
            to: directory.appending(path: "package.json"), atomically: true, encoding: .utf8)
        try "export default 1".write(
            to: directory.appending(path: "widgets/now-playing.js"), atomically: true,
            encoding: .utf8)
        return InstalledExtension(
            manifest: try RaycastExtensionManifest.load(directory: directory), directory: directory)
    }

    private static let manifest = """
        {
          "name": "spotify-player",
          "title": "Spotify Player",
          "author": "mattisssa",
          "widgets": [
            {"name": "now-playing", "title": "Now Playing", "interval": "1m"}
          ]
        }
        """
}
