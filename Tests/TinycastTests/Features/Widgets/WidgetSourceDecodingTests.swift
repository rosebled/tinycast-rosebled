import Foundation
import Testing

@testable import Tinycast

struct WidgetSourceDecodingTests {
    @Test func anOldExtensionPlacementStillDecodes() throws {
        let json = """
            {"id":"A2C01F7C-3F0D-4A5A-9A5E-2B9B0E8A6D11",
             "source":{"extensionWidget":{"extensionName":"linear","widgetName":"issues"}},
             "span":6}
            """
        let placement = try JSONDecoder().decode(WidgetPlacement.self, from: Data(json.utf8))
        #expect(placement.span == 6)
        #expect(
            placement.source == .extensionWidget(extensionName: "linear", widgetName: "issues"))
        #expect(placement.source.builtInWidget == nil)
    }

    @Test func aBuiltInCardSurvivesItsOwnRoundTrip() throws {
        let source = WidgetSource.builtIn(.nowPlaying)
        let data = try JSONEncoder().encode(source)
        #expect(try JSONDecoder().decode(WidgetSource.self, from: data) == source)
        #expect(source.builtInWidget == .nowPlaying)
        #expect(source.extensionWidget == nil)
    }

    @Test func everyBuiltInCardHasItsOwnStableName() {
        let names = BuiltInWidget.allCases.map(\.rawValue)
        #expect(
            names == [
                "schedule", "note", "currency", "weather", "nowPlaying", "worldClocks", "flightTracker",
                "aiUsage", "chatSessions", "cpu", "memory", "network",
            ])
    }

    /// The row a real install saved on 0.22.0: three built-in cards, span 4 each, copied exactly.
    @Test @MainActor func aSavedRowFileOpensWithItsThreePlacements() throws {
        let scratch = try ScratchDirectory("widget-row-saved")
        let file = scratch.url.appending(path: "widget-row.json")
        let json = """
            {"placements":[{"span":4,"id":"F5F2564C-E0FD-46DC-9BCF-CAC2C6C20438","source":{"builtIn":{"_0":"nowPlaying"}}},{"span":4,"id":"254D8D6D-60CB-4CBD-A19E-2BD0991729F3","source":{"builtIn":{"_0":"weather"}}},{"span":4,"id":"FB334160-58A8-4CF6-A372-C766AAF3EF9C","source":{"builtIn":{"_0":"schedule"}}}],"isHidden":false}
            """
        try Data(json.utf8).write(to: file)
        let store = WidgetRowStore(fileURL: file)
        #expect(store.placements.map(\.source) == [
            .builtIn(.nowPlaying), .builtIn(.weather), .builtIn(.schedule)])
        #expect(store.placements.map(\.span) == [4, 4, 4])
        #expect(store.placements.map { $0.id.uuidString } == [
            "F5F2564C-E0FD-46DC-9BCF-CAC2C6C20438", "254D8D6D-60CB-4CBD-A19E-2BD0991729F3",
            "FB334160-58A8-4CF6-A372-C766AAF3EF9C",
        ])
        #expect(store.isHidden == false)
    }

    @Test @MainActor func anOldRowFileOpensWithItsExtensionCards() throws {
        let scratch = try ScratchDirectory("widget-row-old-source")
        let file = scratch.url.appending(path: "widget-row.json")
        let json = """
            {"placements":[
              {"id":"A2C01F7C-3F0D-4A5A-9A5E-2B9B0E8A6D11",
               "source":{"extensionWidget":{"extensionName":"linear","widgetName":"issues"}},
               "span":12}
            ],"isHidden":false}
            """
        try Data(json.utf8).write(to: file)
        let store = WidgetRowStore(fileURL: file)
        #expect(store.placements.count == 1)
        #expect(
            store.placements.first?.source
                == .extensionWidget(extensionName: "linear", widgetName: "issues"))
        #expect(store.placements.first?.span == 12)
    }
}
