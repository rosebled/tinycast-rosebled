import Foundation
import Testing

@testable import Tinycast

@MainActor
struct ExtensionWidgetStoreTests {
    @Test func aFrameSurvivesARelaunch() throws {
        let scratch = try ScratchDirectory("widget-frames")
        let file = scratch.url.appending(path: "extension-widgets.json")
        let store = ExtensionWidgetStore(fileURL: file)
        let first = UUID()
        let second = UUID()
        store.record(
            content: try Self.content(), error: nil, digest: "build-1",
            now: Date(timeIntervalSince1970: 1_700_000_000), for: first)
        store.flush()

        let reopened = ExtensionWidgetStore(fileURL: file)
        let snapshot = try #require(reopened.snapshot(for: first))
        #expect(snapshot.digest == "build-1")
        #expect(snapshot.content?.template == .list)
        #expect(snapshot.error == nil)
        #expect(reopened.snapshot(for: second) == nil)
    }

    @Test func aNewerBuildDropsTheFrameItReplaced() throws {
        let scratch = try ScratchDirectory("widget-digest")
        let store = ExtensionWidgetStore(fileURL: scratch.url.appending(path: "widgets.json"))
        let placement = UUID()
        store.record(
            content: try Self.content(), error: nil, digest: "old",
            now: Date(timeIntervalSince1970: 1_700_000_000), for: placement)

        store.retainSnapshots(matching: [placement: "old"])
        #expect(store.snapshot(for: placement) != nil)

        store.retainSnapshots(matching: [placement: "new"])
        #expect(store.snapshot(for: placement) == nil)
    }

    @Test func aCardOutOfTheRowKeepsNoFrame() throws {
        let scratch = try ScratchDirectory("widget-prune")
        let store = ExtensionWidgetStore(fileURL: scratch.url.appending(path: "widgets.json"))
        let placement = UUID()
        store.record(
            content: try Self.content(), error: nil, digest: "a",
            now: Date(timeIntervalSince1970: 1_700_000_000), for: placement)

        store.retainSnapshots(matching: [:])
        #expect(store.snapshot(for: placement) == nil)
    }

    @Test func aFailureKeepsTheLastFrameAndBacksOff() throws {
        let scratch = try ScratchDirectory("widget-failure")
        let store = ExtensionWidgetStore(fileURL: scratch.url.appending(path: "widgets.json"))
        let placement = UUID()
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        store.record(content: try Self.content(), error: nil, digest: "a", now: start, for: placement)
        store.record(
            content: nil, error: "It broke.", digest: "a", now: start.addingTimeInterval(60),
            for: placement)

        let snapshot = try #require(store.snapshot(for: placement))
        #expect(snapshot.error == "It broke.")
        #expect(snapshot.content != nil)
        #expect(snapshot.consecutiveFailures == 1)
        #expect(snapshot.lastRun == start.addingTimeInterval(60))

        store.record(
            content: try Self.content(), error: nil, digest: "a",
            now: start.addingTimeInterval(120), for: placement)
        #expect(store.snapshot(for: placement)?.consecutiveFailures == 0)
        #expect(store.snapshot(for: placement)?.error == nil)
    }

    @Test func aDroppedCardForgetsItsFrame() throws {
        let scratch = try ScratchDirectory("widget-remove")
        let store = ExtensionWidgetStore(fileURL: scratch.url.appending(path: "widgets.json"))
        let spotify = UUID()
        let linear = UUID()
        store.record(
            content: try Self.content(), error: nil, digest: "a",
            now: Date(timeIntervalSince1970: 1_700_000_000), for: spotify)
        store.record(
            content: try Self.content(), error: nil, digest: "a",
            now: Date(timeIntervalSince1970: 1_700_000_000), for: linear)

        store.remove(ids: [spotify])
        #expect(store.snapshot(for: spotify) == nil)
        #expect(store.snapshot(for: linear) != nil)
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
