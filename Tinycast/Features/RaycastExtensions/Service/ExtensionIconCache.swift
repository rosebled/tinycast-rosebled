import AppKit

/// An extension's artwork; docs/features/extensions.md says why it draws smaller.
enum ExtensionIconCache {
    /// Below `IconCache.appIconExtent`; change it only against a rendered strip of icons.
    static let extent: CGFloat = 0.76

    /// `NSCache` is thread-safe but not `Sendable`, so assert the guarantee once here.
    private final class Cache: @unchecked Sendable {
        let storage: NSCache<NSString, NSImage>

        init() {
            let storage = NSCache<NSString, NSImage>()
            storage.totalCostLimit = 16 * 1024 * 1024
            self.storage = storage
        }
    }

    /// Its own budget: Detail markdown caches images far larger than a row icon.
    private static let cache = Cache()

    /// Palette hide drops upstream's fitted bitmaps; extension artwork is multi-MB too.
    static func purge() {
        cache.storage.removeAllObjects()
    }

    /// A freshly-decoded, thereafter-immutable `NSImage` is safe to move across the actor boundary.
    private struct Decoded: @unchecked Sendable {
        let image: NSImage?
    }

    // MARK: - Shipped with the extension

    /// Cache-only, so a warm row paints on the same frame.
     @MainActor static func cached(atPath path: String) -> NSImage? {
        cachedArtwork(atPath: path, extent: extent)
    }

    /// Read from the file: `NSWorkspace` would answer a PNG with the generic document icon.
     @MainActor static func icon(atPath path: String) -> NSImage {
        guard FileManager.default.fileExists(atPath: path) else {
            return IconCache.symbolIcon(named: "puzzlepiece.extension")
        }
        return artwork(atPath: path, extent: extent)
    }

    static func loadAsync(atPath path: String) async -> NSImage? {
        guard FileManager.default.fileExists(atPath: path) else {
            return IconCache.symbolIcon(named: "puzzlepiece.extension")
        }
        return await loadArtworkAsync(atPath: path, extent: extent)
    }

    /// Keyed by resolved path and extent, so a surface flip decodes its own variant.
     @MainActor static func artwork(atPath path: String, extent: CGFloat) -> NSImage {
        let resolved = appearanceVariant(of: path)
        let key = artworkKey(resolved, extent)
        if let cached = cache.storage.object(forKey: key) { return cached }
        guard let source = NSImage(contentsOfFile: resolved) else {
            return IconCache.symbolIcon(named: "questionmark.square.dashed")
        }
        let (icon, cost) = IconCache.fitted(source, to: extent)
        cache.storage.setObject(icon, forKey: key, cost: cost)
        return icon
    }

    /// `icon@dark.png` beside `icon.png` is what extensions ship for dark mode.
     @MainActor static func appearanceVariant(of path: String) -> String {
        appearanceVariant(of: path, isDark: NSApp.effectiveAppearance.isDark)
    }

    static func appearanceVariant(of path: String, isDark: Bool) -> String {
        guard isDark else { return path }
        let url = URL(fileURLWithPath: path)
        let ext = url.pathExtension
        let base = url.deletingPathExtension().path
        let dark = ext.isEmpty ? base + "@dark" : "\(base)@dark.\(ext)"
        return FileManager.default.fileExists(atPath: dark) ? dark : path
    }

     @MainActor static func cachedArtwork(atPath path: String, extent: CGFloat) -> NSImage? {
        cache.storage.object(forKey: artworkKey(appearanceVariant(of: path), extent))
    }

    static func loadArtworkAsync(atPath path: String, extent: CGFloat) async -> NSImage? {
        if let cached = await cachedArtwork(atPath: path, extent: extent) { return cached }
        let resolved = await appearanceVariant(of: path)
        let key = artworkKey(resolved, extent)
        let decoded = await Task.detached(priority: .userInitiated) {
            guard let source = NSImage(contentsOfFile: resolved) else {
                return Decoded(image: nil)
            }
            return Decoded(image: IconCache.fitted(source, to: extent).0)
        }.value
        guard let image = decoded.image else { return nil }
        cache.storage.setObject(image, forKey: key, cost: Int(image.size.width * image.size.height * 4))
        return image
    }

    /// The launcher row's icon: the dark sibling resolved now, the stamp retiring a stale bitmap.
     @MainActor static func entryIcon(atPath path: String) -> EntryIcon {
        let resolved = appearanceVariant(of: path)
        return .image(
            path: resolved, stamp: FileIconStamp.value(for: URL(fileURLWithPath: resolved)))
    }

    private static func artworkKey(_ path: String, _ extent: CGFloat) -> NSString {
        ("artwork:\(extent):" + path) as NSString
    }

    /// Never rasterized: fitting flattens a GIF to its first frame.
    static func loadOriginalAsync(atPath path: String) async -> NSImage? {
        let key = originalKey(path)
        if let cached = cache.storage.object(forKey: key) { return cached }
        let decoded = await Task.detached(priority: .userInitiated) {
            Decoded(image: NSImage(contentsOfFile: path))
        }.value
        guard let image = decoded.image else { return nil }
        cache.storage.setObject(image, forKey: key, cost: Int(image.size.width * image.size.height * 4))
        return image
    }

    // MARK: - Carried inline by the extension

    /// Uncached and unfitted: the payload is resident and the extension has sized it.
    static func loadInlineAsync(_ url: URL, palette: [String: String]) async -> NSImage? {
        guard let data = inlineData(url) else { return nil }
        let names = isSVG(url) ? palette : [:]
        return await Task.detached(priority: .userInitiated) {
            Decoded(image: NSImage(data: resolvingPaletteNames(in: data, palette: names)))
        }.value.image
    }

    /// No renderer knows a `raycast-*` colour keyword, so the shape would draw nothing.
    private static func resolvingPaletteNames(in data: Data, palette: [String: String]) -> Data {
        guard let source = String(data: data, encoding: .utf8) else { return data }
        let resolved = rewritingNames(in: source, palette: palette) ?? source
        let rewritten = resolved.replacing(#/(fill|stroke)(\s*=\s*["']|\s*:\s*)transparent\b/#) {
            "\($0.1)\($0.2)none"
        }
        return Data(rewritten.utf8)
    }

    /// Whole names only: `raycast-red` sits inside `raycast-red-invented`.
    private static func rewritingNames(in text: String, palette: [String: String]) -> String? {
        // `.literal`: the default search is Unicode-canonical and costs 3x on a long payload.
        guard text.range(of: paletteNamePrefix, options: .literal) != nil else { return nil }
        var resolved = ""
        var rest = Substring(text)
        while let match = rest.range(of: paletteNamePrefix, options: .literal) {
            let name = rest[match.lowerBound...].prefix { paletteNameCharacters.contains($0) }
            resolved += rest[..<match.lowerBound]
            resolved += palette[String(name)] ?? String(name)
            rest = rest[name.endIndex...]
        }
        return resolved + rest
    }

    private static let paletteNamePrefix = "raycast-"
    private static let paletteNameCharacters = Set("abcdefghijklmnopqrstuvwxyz-")

    /// Case-insensitive, since a media type is: `image/SVG+XML` is a legal spelling.
    private static func isSVG(_ url: URL) -> Bool {
        let text = url.absoluteString
        guard let comma = text.firstIndex(of: ",") else { return false }
        return text[..<comma].range(of: "svg", options: .caseInsensitive) != nil
    }

    /// Minus any query: Detail markdown appends Raycast's `?raycast-width=…` hints.
    private static func inlineData(_ url: URL) -> Data? {
        let text = url.absoluteString
        guard let comma = text.firstIndex(of: ",") else { return nil }
        let payload = String(text[text.index(after: comma)...].prefix { $0 != "?" })
        guard text[..<comma].hasSuffix(";base64") else {
            return payload.removingPercentEncoding.map { Data($0.utf8) }
        }
        return Data(base64Encoded: payload, options: .ignoreUnknownCharacters)
    }

    // MARK: - Fetched by the extension

    /// A failure caches nothing, so a transient error retries; `asIcon` is off for markdown images.
    static func loadRemoteAsync(_ url: URL, asIcon: Bool = true) async -> NSImage? {
        let key = remoteKey(url, asIcon: asIcon)
        if let cached = cache.storage.object(forKey: key) { return cached }
        guard let (data, _) = try? await session.data(from: url) else { return nil }
        let decoded = await Task.detached(priority: .userInitiated) {
            Decoded(image: NSImage(data: data))
        }.value
        guard let source = decoded.image else { return nil }
        guard asIcon else {
            cache.storage.setObject(source, forKey: key, cost: Int(source.size.width * source.size.height * 4))
            return source
        }
        let (icon, cost) = IconCache.fitted(source, to: extent)
        cache.storage.setObject(icon, forKey: key, cost: cost)
        return icon
    }

    /// Cacheless, never `URLSession.shared`: an extension names these URLs.
    private static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.urlCache = nil
        return URLSession(configuration: config)
    }()

    private static func originalKey(_ path: String) -> NSString { ("raw:" + path) as NSString }
    private static func remoteKey(_ url: URL, asIcon: Bool) -> NSString {
        ((asIcon ? "remote:" : "full:") + url.absoluteString) as NSString
    }
}
