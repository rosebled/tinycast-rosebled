import Foundation
import Testing

@testable import Tinycast

struct ExtensionWidgetManifestTests {
    @Test func aWidgetsOnlyManifestIsAnExtension() throws {
        let manifest = try #require(RaycastExtensionManifest(json: Self.manifest))
        #expect(manifest.commands.isEmpty)
        #expect(manifest.widgets.map(\.name) == ["now-playing-widget"])
    }

    @Test func aManifestWithNeitherCommandsNorWidgetsIsNotAnExtension() {
        #expect(RaycastExtensionManifest(json: ["name": "empty", "commands": []]) == nil)
        #expect(RaycastExtensionManifest(json: ["name": "empty", "widgets": []]) == nil)
        #expect(RaycastExtensionManifest(json: ["name": "empty"]) == nil)
    }

    @Test func aWidgetArrivesWithItsTitleIconAndDescription() throws {
        let widget = try #require(RaycastExtensionManifest(json: Self.manifest)?.widgets.first)
        #expect(widget.title == "Spotify Player")
        #expect(widget.description == "What's playing right now.")
        #expect(widget.icon == "extension-icon.png")
        #expect(widget.id == "now-playing-widget")
    }

    @Test(arguments: [("1m", 60), ("5s", 10), ("2h", 7200), ("1d", 86400), ("1w", nil)])
    func aWidgetIntervalKeepsTheMenuBarFloor(_ raw: String, _ expected: TimeInterval?) throws {
        var json = Self.manifest
        json["widgets"] = [["name": "now-playing-widget", "interval": raw]]
        let widget = try #require(RaycastExtensionManifest(json: json)?.widgets.first)
        #expect(widget.interval == expected)
        #expect(widget.intervalRaw == raw)
    }

    @Test func aWidgetWithNoIntervalHasNoSchedule() throws {
        var json = Self.manifest
        json["widgets"] = [["name": "now-playing-widget"]]
        let widget = try #require(RaycastExtensionManifest(json: json)?.widgets.first)
        #expect(widget.interval == nil)
        #expect(widget.intervalRaw == nil)
    }

    @Test func aWidgetCarriesItsOwnPreferences() throws {
        let widget = try #require(RaycastExtensionManifest(json: Self.manifest)?.widgets.first)
        let preference = try #require(widget.preferences.first)
        #expect(preference.name == "mode")
        #expect(preference.kind == .dropdown)
        #expect(preference.required)
        #expect(preference.options.map(\.value) == ["all", "favs"])
    }

    private static var manifest: [String: Any] { [
        "name": "spotify-player",
        "title": "Spotify Player",
        "author": "mattisssa",
        "icon": "extension-icon.png",
        "widgets": [
            [
                "name": "now-playing-widget",
                "title": "Spotify Player",
                "description": "What's playing right now.",
                "icon": "extension-icon.png",
                "interval": "1m",
                "preferences": [
                    [
                        "name": "mode",
                        "type": "dropdown",
                        "required": true,
                        "data": [
                            ["title": "All", "value": "all"],
                            ["title": "Favorites", "value": "favs"]
                        ]
                    ]
                ]
            ]
        ]
    ] }
}
