import Foundation
import Testing

@testable import Tinycast

struct ExtensionWidgetContentTests {
    @Test func aListKeepsItsLayoutItemsAndAccessories() throws {
        let content = try #require(ExtensionWidgetContent(node: try Self.node(Self.list)))
        #expect(content.template == .list)
        let list = try #require(content.list)
        #expect(list.layout == .rows)
        #expect(list.items.map(\.title) == ["First", "Second"])
        #expect(list.items[0].id == "first")
        #expect(list.items[0].subtitle?.value == "2h ago")
        #expect(list.items[0].subtitle?.color == .value("secondaryText"))
        #expect(list.items[0].accessories.first?.text?.value == "3")
        #expect(list.items[0].accessories.first?.tooltip == "three")
        #expect(list.items[1].id == nil)
    }

    @Test func aListWithNoLayoutDrawsTiles() throws {
        let content = try #require(ExtensionWidgetContent(node: try Self.node(Self.layoutlessList)))
        #expect(content.list?.layout == .tiles)
    }

    @Test func statsKeepTheirRingsAndStaleness() throws {
        let content = try #require(ExtensionWidgetContent(node: try Self.node(Self.stats)))
        let stats = try #require(content.stats)
        #expect(stats.count == 2)
        #expect(stats[0].title == "Memory")
        #expect(stats[0].value == "36%")
        #expect(stats[0].fraction == 0.36)
        #expect(stats[0].color == .value("blue"))
        #expect(stats[1].isStale)
        #expect(stats[1].tooltip == "an hour old")
    }

    @Test func gaugesKeepTheirVariant() throws {
        let content = try #require(ExtensionWidgetContent(node: try Self.node(Self.gauges)))
        let gauges = try #require(content.gauges)
        #expect(gauges.variant == .dial)
        #expect(gauges.items.first?.value == "62°C")
        #expect(gauges.items.first?.subtitle == "CPU")
    }

    @Test func mediaKeepsPlaybackStateAndItsControls() throws {
        let content = try #require(ExtensionWidgetContent(node: try Self.node(Self.media)))
        #expect(content.template == .media)
        let media = try #require(content.media)
        #expect(media.title == "Weightless")
        #expect(media.artist == "Marconi Union")
        #expect(media.position == 42)
        #expect(media.duration == 480)
        #expect(media.isPlaying)
        #expect(media.observedAt == Date(timeIntervalSince1970: 1_765_456_800))
        #expect(media.hasTogglePlayback)
        #expect(!media.hasNext)
    }

    @Test func aTimerCountsDownToAnInstant() throws {
        let content = try #require(ExtensionWidgetContent(node: try Self.node(Self.timer)))
        let timer = try #require(content.timer)
        #expect(timer.title == "Pasta")
        #expect(timer.endsAt == Date(timeIntervalSince1970: 1_765_456_900))
        #expect(timer.duration == 600_000)
    }

    @Test func anEmptyStateRidesOnItsTemplate() throws {
        let content = try #require(ExtensionWidgetContent(node: try Self.node(Self.timer)))
        #expect(content.emptyState?.title == "No timer")
    }

    @Test func aRootThatIsNotATemplateHasNoContent() throws {
        #expect(ExtensionWidgetContent(node: try Self.node(Self.listWithWrongRoot)) == nil)
    }

    @Test func itemsAreCappedAtTwelve() throws {
        let content = try #require(ExtensionWidgetContent(node: try Self.node(Self.thirteenItems)))
        #expect(content.list?.items.count == ExtensionWidgetContent.maximumItems)
    }

    @Test func theFirstCallbackActionIsTheCardsPrimaryAndEachItemsItsOwn() throws {
        let root = try Self.node(Self.actions)
        let actions = try ExtensionWidgetActions(node: root)
        #expect(actions.card == "2:onAction")
        #expect(actions.items["first"] == "6:onAction")
        #expect(actions.items["second"] == nil)
        #expect(actions.togglePlayback == nil)
    }

    @Test func aSubmenuIsNotWalkedForAPrimaryAction() throws {
        let actions = try ExtensionWidgetActions(node: try Self.node(Self.submenuOnly))
        #expect(actions.card == nil)
    }

    @Test func anActionTheHostPerformsIsRefused() throws {
        let root = try Self.node(Self.hostAction)
        #expect(throws: ExtensionWidgetActions.ValidationError.notACallback) {
            _ = try ExtensionWidgetActions(node: root)
        }
    }

    @Test func theRefusalSaysWhatWidgetsRun() {
        #expect(
            ExtensionWidgetActions.ValidationError.notACallback.localizedDescription
                == "Widgets support callback actions only.")
    }

    // MARK: - Fixtures

    private static func node(
        _ json: String, sourceLocation: SourceLocation = #_sourceLocation
    ) throws -> RenderNode {
        let parsed = try JSONSerialization.jsonObject(with: Data(json.utf8))
        let object = try #require(parsed as? [String: Any], sourceLocation: sourceLocation)
        return try #require(RenderNode(json: object), sourceLocation: sourceLocation)
    }

    private static let list = """
        {"id": 1, "type": "Widget.List", "props": {"isLoading": false, "layout": "rows"},
         "children": [
           {"id": 2, "type": "Widget.List.Item",
            "props": {"id": "first", "title": "First", "subtitle": {"value": "2h ago", "color": "secondaryText"},
                      "accessories": [{"text": {"value": "3"}, "tooltip": "three"}]},
            "children": []},
           {"id": 3, "type": "Widget.List.Item", "props": {"title": "Second"}, "children": []}
         ]}
        """

    private static let layoutlessList = """
        {"id": 1, "type": "Widget.List", "props": {},
         "children": [{"id": 2, "type": "Widget.List.Item", "props": {"title": "Only"}, "children": []}]}
        """

    private static let listWithWrongRoot = """
        {"id": 1, "type": "List", "props": {}, "children": []}
        """

    private static let stats = """
        {"id": 1, "type": "Widget.Stats", "props": {"isLoading": false},
         "children": [
           {"id": 2, "type": "Widget.Stats.Item",
            "props": {"id": "memory", "title": "Memory", "value": "36%", "fraction": 0.36, "color": "blue"},
            "children": []},
           {"id": 3, "type": "Widget.Stats.Item",
            "props": {"title": "Disk", "value": "81%", "isStale": true, "tooltip": "an hour old"},
            "children": []}
         ]}
        """

    private static let gauges = """
        {"id": 1, "type": "Widget.Gauges", "props": {"variant": "dial"},
         "children": [
           {"id": 2, "type": "Widget.Gauges.Item",
            "props": {"title": "CPU", "subtitle": "CPU", "value": "62°C", "fraction": 0.62},
            "children": []}
         ]}
        """

    private static let media = """
        {"id": 1, "type": "Widget.Media",
         "props": {"isLoading": false,
                   "media": {"title": "Weightless", "artist": "Marconi Union", "position": 42,
                             "duration": 480, "observedAt": 1765456800000, "isPlaying": true},
                   "onTogglePlayback": {"$fn": "1:onTogglePlayback"}},
         "children": []}
        """

    private static let timer = """
        {"id": 1, "type": "Widget.Timer",
         "props": {"title": "Pasta", "endsAt": 1765456900000, "duration": 600000},
         "children": [
           {"id": 2, "type": "Widget.EmptyState", "props": {"title": "No timer"}, "children": []}
         ]}
        """

    private static var thirteenItems: String {
        let items = (1...13).map { index in
            """
            {"id": \(index + 1), "type": "Widget.List.Item",
             "props": {"id": "\(index)", "title": "Item \(index)"}, "children": []}
            """
        }
        return """
            {"id": 1, "type": "Widget.List", "props": {},
             "children": [\(items.joined(separator: ","))]}
            """
    }

    private static let actions = """
        {"id": 1, "type": "Widget.List",
         "props": {"actions": {"id": 2, "type": "ActionPanel",
                               "props": {}, "children": [
                                 {"id": 3, "type": "ActionPanel.Section", "props": {}, "children": [
                                   {"id": 4, "type": "Action",
                                    "props": {"title": "Skip", "onAction": {"$fn": "2:onAction"}},
                                    "children": []}
                                 ]}
                               ]}},
         "children": [
           {"id": 5, "type": "Widget.List.Item",
            "props": {"id": "first", "title": "First",
                      "actions": {"id": 6, "type": "ActionPanel", "props": {}, "children": [
                        {"id": 7, "type": "Action",
                         "props": {"title": "Play", "onAction": {"$fn": "6:onAction"}}, "children": []}
                      ]}},
            "children": []},
           {"id": 8, "type": "Widget.List.Item", "props": {"id": "second", "title": "Second",
            "actions": {"id": 9, "type": "ActionPanel", "props": {}, "children": []}}, "children": []}
         ]}
        """

    private static let submenuOnly = """
        {"id": 1, "type": "Widget.Status",
         "props": {"title": "All systems operational",
                   "actions": {"id": 2, "type": "ActionPanel", "props": {}, "children": [
                     {"id": 3, "type": "ActionPanel.Submenu", "props": {"title": "More"}, "children": [
                       {"id": 4, "type": "Action",
                        "props": {"title": "Copy", "onAction": {"$fn": "4:onAction"}}, "children": []}
                     ]}
                   ]}},
         "children": []}
        """

    private static let hostAction = """
        {"id": 1, "type": "Widget.Status",
         "props": {"title": "All systems operational",
                   "actions": {"id": 2, "type": "ActionPanel", "props": {}, "children": [
                     {"id": 3, "type": "Action",
                      "props": {"title": "Copy", "nonCallback": true, "onAction": {"$fn": "3:onAction"}},
                      "children": []}
                   ]}},
         "children": []}
        """
}
