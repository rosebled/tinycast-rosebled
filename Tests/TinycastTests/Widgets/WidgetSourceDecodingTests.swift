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
