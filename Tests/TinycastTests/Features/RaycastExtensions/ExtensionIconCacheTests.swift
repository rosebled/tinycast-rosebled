import AppKit
import Foundation
import Testing

@testable import Tinycast

struct ExtensionIconCacheTests {
    @Test func aDarkSurfaceResolvesTheDarkSibling() throws {
        let scratch = try ScratchDirectory("raycast-icon-variant")
        let icon = scratch.url.appending(path: "icon.png")
        let dark = scratch.url.appending(path: "icon@dark.png")
        try Data().write(to: icon)
        try Data().write(to: dark)

        #expect(ExtensionIconCache.appearanceVariant(of: icon.path, isDark: true) == dark.path)
        #expect(ExtensionIconCache.appearanceVariant(of: icon.path, isDark: false) == icon.path)
    }

    @Test func aDarkSurfaceWithoutASiblingKeepsTheOriginal() throws {
        let scratch = try ScratchDirectory("raycast-icon-no-sibling")
        let icon = scratch.url.appending(path: "icon.png")
        try Data().write(to: icon)

        #expect(ExtensionIconCache.appearanceVariant(of: icon.path, isDark: true) == icon.path)
    }

    @Test func anExtensionlessNameGainsTheSuffixWithoutADot() throws {
        let scratch = try ScratchDirectory("raycast-icon-extensionless")
        let icon = scratch.url.appending(path: "icon")
        let dark = scratch.url.appending(path: "icon@dark")
        try Data().write(to: icon)
        try Data().write(to: dark)

        #expect(ExtensionIconCache.appearanceVariant(of: icon.path, isDark: true) == dark.path)
    }

    @MainActor @Test func purgeDropsCachedArtwork() async throws {
        let scratch = try ScratchDirectory("raycast-icon-purge")
        let icon = scratch.url.appending(path: "icon.png")
        try square().write(to: icon)
        ExtensionIconCache.purge()

        let loaded = await ExtensionIconCache.loadArtworkAsync(atPath: icon.path, extent: 0.76)
        #expect(loaded != nil)
        #expect(ExtensionIconCache.cachedArtwork(atPath: icon.path, extent: 0.76) != nil)

        ExtensionIconCache.purge()
        #expect(ExtensionIconCache.cachedArtwork(atPath: icon.path, extent: 0.76) == nil)
    }

    private func square() throws -> Data {
        let rep = try #require(
            NSBitmapImageRep(
                bitmapDataPlanes: nil, pixelsWide: 8, pixelsHigh: 8, bitsPerSample: 8,
                samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
        return try #require(rep.representation(using: .png, properties: [:]))
    }
}
