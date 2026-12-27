import Foundation
import Testing

@testable import Tinycast

@MainActor
struct ExtensionWidgetCatalogTests {
    @Test func installCopiesBuiltWidgetsAndNeverTheirMaps() throws {
        let scratch = try ScratchDirectory("widget-install")
        let source = scratch.url.appending(path: "source", directoryHint: .isDirectory)
        let destination = scratch.url.appending(path: "installed", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(
            at: source.appending(path: "widgets", directoryHint: .isDirectory),
            withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true)
        try Self.write(Self.manifest, to: source.appending(path: "package.json"))
        try Self.write("export default 1", to: source.appending(path: "widgets/now-playing.js"))
        try Self.write("{}", to: source.appending(path: "widgets/now-playing.js.map"))

        let installed = try ExtensionCatalog.install(from: source, in: destination)
        let widget = try #require(installed.widget(named: "now-playing"))
        #expect(installed.bundleURL(for: widget) != nil)
        let copied = destination.appending(path: "spotify-player/widgets")
        #expect(FileManager.default.fileExists(atPath: copied.appending(path: "now-playing.js").path))
        #expect(!FileManager.default.fileExists(atPath: copied.appending(path: "now-playing.js.map").path))
    }

    @Test func anExtensionWithNeitherCommandsNorBuiltWidgetsIsRefused() throws {
        let scratch = try ScratchDirectory("widget-install-refused")
        let source = scratch.url.appending(path: "source", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: source, withIntermediateDirectories: true)
        try Self.write(Self.manifest, to: source.appending(path: "package.json"))

        #expect(throws: ExtensionCatalog.InstallError.self) {
            try ExtensionCatalog.install(
                from: source, in: scratch.url.appending(path: "installed"))
        }
    }

    @Test func aWidgetBundleIsLookedForUnderWidgets() throws {
        let scratch = try ScratchDirectory("widget-bundle")
        let directory = scratch.url.appending(path: "spotify-player", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(
            at: directory.appending(path: "widgets", directoryHint: .isDirectory),
            withIntermediateDirectories: true)
        try Self.write(Self.manifest, to: directory.appending(path: "package.json"))
        try Self.write("export default 1", to: directory.appending(path: "widgets/now-playing.js"))
        let manifest = try RaycastExtensionManifest.load(directory: directory)
        let installed = InstalledExtension(manifest: manifest, directory: directory)
        let widget = try #require(installed.widget(named: "now-playing"))
        #expect(installed.bundleURL(for: widget)?.lastPathComponent == "now-playing.js")
        #expect(installed.widget(named: "missing") == nil)
    }

    private static func write(_ text: String, to url: URL) throws {
        try text.write(to: url, atomically: true, encoding: .utf8)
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
