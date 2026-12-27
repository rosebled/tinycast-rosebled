import Foundation
import Testing

@testable import Tinycast

@MainActor
struct ExtensionWidgetStoreTests {
    @Test func placementsAndFramesSurviveARelaunch() throws {
        let scratch = try ScratchDirectory("widget-store")
        let file = scratch.url.appending(path: "extension-widgets.json")
        let store = ExtensionWidgetStore(fileURL: file)
        let first = try #require(store.add(extensionName: "spotify-player", widgetName: "now-playing"))
        let second = try #require(store.add(extensionName: "linear", widgetName: "issues"))
        #expect(store.placements.map(\.span) == [6, 6])

        store.setSpans([3, 9])
        #expect(store.placements.map(\.span) == [3, 9])
        store.record(
            content: try Self.content(), error: nil, digest: "build-1",
            now: Date(timeIntervalSince1970: 1_700_000_000), for: first.id)
        store.flush()

        let reopened = ExtensionWidgetStore(fileURL: file)
        #expect(reopened.placements.map(\.id) == [first.id, second.id])
        #expect(reopened.placements.map(\.extensionName) == ["spotify-player", "linear"])
        #expect(reopened.placements.map(\.span) == [3, 9])
        let snapshot = try #require(reopened.snapshot(for: first.id))
        #expect(snapshot.digest == "build-1")
        #expect(snapshot.content?.template == .list)
        #expect(snapshot.error == nil)
        #expect(reopened.snapshot(for: second.id) == nil)
    }

    @Test func aNewerBuildDropsTheFrameItReplaced() throws {
        let scratch = try ScratchDirectory("widget-digest")
        let store = ExtensionWidgetStore(fileURL: scratch.url.appending(path: "widgets.json"))
        let placement = try #require(store.add(extensionName: "spotify-player", widgetName: "now"))
        store.record(
            content: try Self.content(), error: nil, digest: "old",
            now: Date(timeIntervalSince1970: 1_700_000_000), for: placement.id)

        store.retainSnapshots(matching: [placement.id: "old"])
        #expect(store.snapshot(for: placement.id) != nil)

        store.retainSnapshots(matching: [placement.id: "new"])
        #expect(store.snapshot(for: placement.id) == nil)
    }

    @Test func aFailureKeepsTheLastFrameAndBacksOff() throws {
        let scratch = try ScratchDirectory("widget-failure")
        let store = ExtensionWidgetStore(fileURL: scratch.url.appending(path: "widgets.json"))
        let placement = try #require(store.add(extensionName: "linear", widgetName: "issues"))
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        store.record(content: try Self.content(), error: nil, digest: "a", now: start, for: placement.id)
        store.record(
            content: nil, error: "It broke.", digest: "a", now: start.addingTimeInterval(60),
            for: placement.id)

        let snapshot = try #require(store.snapshot(for: placement.id))
        #expect(snapshot.error == "It broke.")
        #expect(snapshot.content != nil)
        #expect(snapshot.consecutiveFailures == 1)
        #expect(snapshot.lastRun == start.addingTimeInterval(60))

        store.record(
            content: try Self.content(), error: nil, digest: "a",
            now: start.addingTimeInterval(120), for: placement.id)
        #expect(store.snapshot(for: placement.id)?.consecutiveFailures == 0)
        #expect(store.snapshot(for: placement.id)?.error == nil)
    }

    @Test func theRowHoldsFourCardsAndRefillsOnEveryChange() throws {
        let scratch = try ScratchDirectory("widget-row")
        let store = ExtensionWidgetStore(fileURL: scratch.url.appending(path: "widgets.json"))
        for index in 1...4 {
            #expect(store.add(extensionName: "ext\(index)", widgetName: "card") != nil)
        }
        #expect(store.placements.map(\.span) == [3, 3, 3, 3])
        #expect(store.add(extensionName: "fifth", widgetName: "card") == nil)

        let first = try #require(store.placements.first)
        store.remove(first.id)
        #expect(store.placements.map(\.extensionName) == ["ext2", "ext3", "ext4"])
        #expect(store.placements.map(\.span) == [4, 4, 4])
    }

    @Test func movingACardReordersTheRow() throws {
        let scratch = try ScratchDirectory("widget-move")
        let store = ExtensionWidgetStore(fileURL: scratch.url.appending(path: "widgets.json"))
        for index in 1...3 {
            store.add(extensionName: "ext\(index)", widgetName: "card")
        }
        store.move(from: 0, to: 2)
        #expect(store.placements.map(\.extensionName) == ["ext2", "ext3", "ext1"])
        store.move(from: 2, to: 5)
        #expect(store.placements.map(\.extensionName) == ["ext2", "ext3", "ext1"])
    }

    @Test func uninstallingAnExtensionTakesItsCardsAndFrames() throws {
        let scratch = try ScratchDirectory("widget-uninstall")
        let store = ExtensionWidgetStore(fileURL: scratch.url.appending(path: "widgets.json"))
        let spotify = try #require(store.add(extensionName: "spotify-player", widgetName: "now"))
        store.add(extensionName: "linear", widgetName: "issues")
        store.record(
            content: try Self.content(), error: nil, digest: "a",
            now: Date(timeIntervalSince1970: 1_700_000_000), for: spotify.id)

        store.removeAll(extension: "spotify-player")
        #expect(store.placements.map(\.extensionName) == ["linear"])
        #expect(store.snapshot(for: spotify.id) == nil)
    }

    @Test func aRowThatNoLongerFitsIsRefilled() throws {
        let scratch = try ScratchDirectory("widget-spans")
        let store = ExtensionWidgetStore(fileURL: scratch.url.appending(path: "widgets.json"))
        store.add(extensionName: "a", widgetName: "card")
        store.add(extensionName: "b", widgetName: "card")
        store.setSpans([5, 7])
        #expect(store.placements.map(\.span) == [6, 6])
        store.setSpans([3])
        #expect(store.placements.map(\.span) == [6, 6])
    }

    private static func content() throws -> ExtensionWidgetContent {
        let json = """
            {"id": 1, "type": "Widget.List", "props": {"layout": "rows"},
             "children": [{"id": 2, "type": "Widget.List.Item", "props": {"title": "First"},
                           "children": []}]}
            """
        let parsed = try JSONSerialization.jsonObject(with: Data(json.utf8))
        let object = try #require(parsed as? [String: Any])
        let root = try #require(RenderNode(json: object))
        return try #require(ExtensionWidgetContent(node: root))
    }
}
