import Foundation
import Testing

@testable import Tinycast

@MainActor
struct WidgetRowStoreTests {
    @Test func theRowAndItsHiddenFlagSurviveARelaunch() throws {
        let scratch = try ScratchDirectory("widget-row-store")
        let file = scratch.url.appending(path: "widget-row.json")
        let store = WidgetRowStore(fileURL: file)
        let first = try #require(store.add(.extensionWidget(extensionName: "spotify-player",
                                                                 widgetName: "now-playing")))
        let second = try #require(store.add(.extensionWidget(extensionName: "linear",
                                                             widgetName: "issues")))
        #expect(store.placements.map(\.span) == [6, 6])
        store.larger(first.id)
        #expect(store.placements.map(\.span) == [8, 4])
        store.setHidden(true)
        store.flush()

        let reopened = WidgetRowStore(fileURL: file)
        #expect(reopened.placements.map(\.id) == [first.id, second.id])
        #expect(reopened.placements.map(\.span) == [8, 4])
        #expect(Self.names(of: reopened) == Self.names(of: store))
        #expect(reopened.isHidden)
    }

    @Test func theRowHoldsFourCardsAndRefillsOnEveryChange() throws {
        let scratch = try ScratchDirectory("widget-row-four")
        let store = WidgetRowStore(fileURL: scratch.url.appending(path: "row.json"))
        for index in 1...4 {
            #expect(store.add(.extensionWidget(extensionName: "ext\(index)", widgetName: "card"))
                != nil)
        }
        #expect(store.placements.map(\.span) == [3, 3, 3, 3])
        #expect(store.add(.extensionWidget(extensionName: "fifth", widgetName: "card")) == nil)

        let first = try #require(store.placements.first)
        store.remove(first.id)
        #expect(Self.names(of: store) == ["ext2", "ext3", "ext4"])
        #expect(store.placements.map(\.span) == [4, 4, 4])
    }

    @Test func aCardAlreadyInTheRowIsNotAddedTwice() throws {
        let scratch = try ScratchDirectory("widget-row-duplicate")
        let store = WidgetRowStore(fileURL: scratch.url.appending(path: "row.json"))
        let source = WidgetSource.extensionWidget(extensionName: "linear", widgetName: "issues")
        #expect(store.add(source) != nil)
        #expect(store.add(source) == nil)
        #expect(store.placements.count == 1)
    }

    @Test func movingACardReordersTheRowOneStepAtATime() throws {
        let scratch = try ScratchDirectory("widget-row-move")
        let store = WidgetRowStore(fileURL: scratch.url.appending(path: "row.json"))
        var ids: [UUID] = []
        for index in 1...3 {
            ids.append(
                try #require(
                    store.add(.extensionWidget(extensionName: "ext\(index)", widgetName: "card"))
                ).id)
        }
        store.move(ids[0], by: 1)
        #expect(Self.names(of: store) == ["ext2", "ext1", "ext3"])
        store.move(ids[0], by: 5)
        #expect(Self.names(of: store) == ["ext2", "ext1", "ext3"])
    }

    @Test func aSizedCardMovesOneStepAtATime() throws {
        let scratch = try ScratchDirectory("widget-row-spans")
        let store = WidgetRowStore(fileURL: scratch.url.appending(path: "row.json"))
        let first = try #require(store.add(.extensionWidget(extensionName: "a", widgetName: "card")))
        store.add(.extensionWidget(extensionName: "b", widgetName: "card"))
        #expect(store.placements.map(\.span) == [6, 6])
        store.larger(first.id)
        #expect(store.placements.map(\.span) == [8, 4])
        store.smaller(first.id)
        #expect(store.placements.map(\.span) == [6, 6])
        store.smaller(first.id)
        #expect(store.placements.map(\.span) == [4, 8])
    }

    @Test func everyRowChangeLandsThroughApply() throws {
        let scratch = try ScratchDirectory("widget-row-apply")
        let store = WidgetRowStore(fileURL: scratch.url.appending(path: "row.json"))
        let first = try #require(store.add(.extensionWidget(extensionName: "a", widgetName: "card")))
        let second = try #require(store.add(.extensionWidget(extensionName: "b", widgetName: "card")))
        store.apply(.resize(first.id, span: 9))
        #expect(store.placements.map(\.span) == [9, 3])
        store.apply(.resize(first.id, span: 5))
        #expect(store.placements.map(\.span) == [9, 3])
        store.apply(.move(second.id, by: -1))
        #expect(Self.names(of: store) == ["b", "a"])
        store.apply(.setHidden(true))
        #expect(store.isHidden)
        store.apply(.remove(second.id))
        #expect(Self.names(of: store) == ["a"])
        #expect(store.placements.map(\.span) == [12])
    }

    @Test func aCardDroppedOnAnotherTakesItsPlace() throws {
        let scratch = try ScratchDirectory("widget-row-drop-onto")
        let store = WidgetRowStore(fileURL: scratch.url.appending(path: "row.json"))
        var ids: [UUID] = []
        for name in ["a", "b", "c"] {
            ids.append(try #require(store.add(.extensionWidget(extensionName: name, widgetName: "card"))).id)
        }
        store.move(ids[0], onto: ids[2])
        #expect(Self.names(of: store) == ["b", "c", "a"])
        store.move(ids[0], onto: ids[1])
        #expect(Self.names(of: store) == ["a", "b", "c"])
        store.move(ids[0], onto: UUID())
        #expect(Self.names(of: store) == ["a", "b", "c"])
    }

    @Test func aCardDroppedInAGapLandsBetweenItsNeighbours() throws {
        let scratch = try ScratchDirectory("widget-row-gap")
        let store = WidgetRowStore(fileURL: scratch.url.appending(path: "row.json"))
        var ids: [UUID] = []
        for name in ["a", "b", "c", "d"] {
            ids.append(try #require(store.add(.extensionWidget(extensionName: name, widgetName: "card"))).id)
        }
        store.move(ids[0], toGap: 2)
        #expect(Self.names(of: store) == ["b", "a", "c", "d"])
        store.move(ids[3], toGap: 0)
        #expect(Self.names(of: store) == ["d", "b", "a", "c"])
        store.move(ids[1], toGap: 4)
        #expect(Self.names(of: store) == ["d", "a", "c", "b"])
        store.move(ids[2], toGap: 2)
        #expect(Self.names(of: store) == ["d", "a", "c", "b"])
    }

    @Test func aPreviewAddedToTheRowKeepsItsId() throws {
        let scratch = try ScratchDirectory("widget-row-preview-id")
        let store = WidgetRowStore(fileURL: scratch.url.appending(path: "row.json"))
        let id = UUID()
        let placement = try #require(store.add(.builtIn(.weather), id: id))
        #expect(placement.id == id)
    }

    @Test func aWidgetDroppedOnACardJoinsInItsPlace() throws {
        let scratch = try ScratchDirectory("widget-row-insert")
        let store = WidgetRowStore(fileURL: scratch.url.appending(path: "row.json"))
        store.add(.extensionWidget(extensionName: "a", widgetName: "card"))
        store.add(.extensionWidget(extensionName: "b", widgetName: "card"))
        store.add(.extensionWidget(extensionName: "c", widgetName: "card"), at: 1)
        #expect(Self.names(of: store) == ["a", "c", "b"])
        store.add(.extensionWidget(extensionName: "d", widgetName: "card"), at: 99)
        #expect(Self.names(of: store) == ["a", "c", "b", "d"])
        #expect(store.add(.extensionWidget(extensionName: "e", widgetName: "card"), at: 0) == nil)
    }

    @Test(arguments: [
        WidgetDragPayload.placement(UUID()), .widget(.builtIn(.weather)),
        .widget(.extensionWidget(extensionName: "spotify-player", widgetName: "now-playing")),
    ])
    func aDraggedWidgetReadsBackAsItself(_ payload: WidgetDragPayload) {
        #expect(WidgetDragPayload(payload.string) == payload)
    }

    @Test func anyOtherDraggedTextIsNotAWidget() {
        #expect(WidgetDragPayload("hello") == nil)
        #expect(WidgetDragPayload("tinycast-widget:{") == nil)
    }

    @Test func droppingIdsTakesThoseCardsAndRefillsTheRow() throws {
        let scratch = try ScratchDirectory("widget-row-drop")
        let store = WidgetRowStore(fileURL: scratch.url.appending(path: "row.json"))
        let spotify = try #require(
            store.add(.extensionWidget(extensionName: "spotify-player", widgetName: "now")))
        store.add(.extensionWidget(extensionName: "linear", widgetName: "issues"))
        store.remove(ids: [spotify.id])
        #expect(Self.names(of: store) == ["linear"])
        #expect(store.placements.map(\.span) == [12])
    }

    private static func names(of store: WidgetRowStore) -> [String] {
        store.placements.compactMap { $0.source.extensionWidget?.extensionName }
    }
}
