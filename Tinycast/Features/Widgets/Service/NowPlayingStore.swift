import AppKit
import Foundation

/// The now-playing card's feed: macOS's Now Playing first, then Spotify and Music, never launched;
/// or only the one app Settings pins it to.
@MainActor
@Observable
final class NowPlayingStore {
    private(set) var track: NowPlayingTrack?
    private(set) var artwork: NSImage?
    /// The playing app's icon, badged on its artwork; nil while the artwork already is that icon.
    private(set) var sourceIcon: NSImage?

    @ObservationIgnored private var poll: Task<Void, Never>?
    @ObservationIgnored private var controlTask: Task<Void, Never>?
    @ObservationIgnored private var artworkTask: Task<Void, Never>?
    @ObservationIgnored private var artworkKey: String?
    @ObservationIgnored private var readGeneration = 0
    @ObservationIgnored private var isReading = false
    @ObservationIgnored private var needsReread = false
    @ObservationIgnored private var isActive = false
    @ObservationIgnored private var pendingToggle: NowPlayingPendingToggle?

    private static let pollInterval: Duration = .seconds(2)
    /// How long a clicked play/pause state outlasts reads of the same track that disagree.
    private static let toggleHold: Duration = .milliseconds(2500)
    /// Extra reads after a control, timed from its end, since apps report their new state late.
    private static let controlRereads: [Duration] = [.milliseconds(300), .seconds(1)]

    func start() {
        guard !isActive else { return }
        isActive = true
        poll = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                await self.refresh()
                try? await Task.sleep(for: Self.pollInterval)
            }
        }
    }

    func stop() {
        isActive = false
        needsReread = false
        readGeneration &+= 1
        poll?.cancel()
        poll = nil
        controlTask?.cancel()
        controlTask = nil
        artworkTask?.cancel()
        artworkTask = nil
        artworkKey = nil
        pendingToggle = nil
    }

    /// A read asked for mid-read runs once that one lands, so a control's reread is never lost.
    func refresh() async {
        guard isActive else { return }
        guard !isReading else {
            needsReread = true
            return
        }
        isReading = true
        defer { isReading = false }
        repeat {
            needsReread = false
            readGeneration &+= 1
            let generation = readGeneration
            let preferred = await readTrack(generation: generation)
            // A stop and restart mid-read leaves a reread pending, which the loop still honours.
            guard isActive, generation == readGeneration else { continue }
            let shown = resolvePendingToggle(preferred)
            track = shown
            loadArtwork(for: shown)
        } while needsReread && isActive
    }

    func togglePlayPause() {
        if isActive, let current = track {
            // A read begun before the click still reports the state it toggled away from.
            readGeneration &+= 1
            pendingToggle = NowPlayingPendingToggle(
                after: current, until: .now + Self.toggleHold)
            track = current.playing(!current.isPlaying)
        }
        control(.togglePlayPause, script: "playpause")
    }

    func previous() {
        endPendingToggle()
        control(.previous, script: "previous track")
    }

    func next() {
        endPendingToggle()
        control(.next, script: "next track")
    }

    /// Previous can restart the same song playing, which a held pause would hide.
    private func endPendingToggle() {
        pendingToggle = nil
        readGeneration &+= 1
    }

    /// The bridge answers for any app; a script runs only when it could not, and only if running.
    private func readTrack(generation: Int) async -> NowPlayingTrack? {
        if let pinned = Self.sourceChoice.pinnedSource {
            return isRunning(pinned) ? await Self.read(pinned) : nil
        }
        let spotifyRunning = isRunning(.spotify)
        let musicRunning = isRunning(.music)
        switch await NowPlayingBridgeClient.read() {
        case .track(let track):
            return track
        case .nothing where !spotifyRunning && !musicRunning:
            return nil
        case .nothing, .unreadable:
            break
        }
        guard isActive, generation == readGeneration else { return nil }
        let spotifyTrack = spotifyRunning ? await Self.read(.spotify) : nil
        guard isActive, generation == readGeneration else { return nil }
        let musicTrack = musicRunning ? await Self.read(.music) : nil
        return NowPlayingTrack.preferred(spotify: spotifyTrack, music: musicTrack)
    }

    private func control(_ command: NowPlayingBridgeClient.Command, script: String) {
        guard isActive, let source = track?.source else { return }
        controlTask?.cancel()
        controlTask = Task { [weak self] in
            if source == .system {
                await NowPlayingBridgeClient.send(command)
            } else {
                await Self.run(script, on: source)
            }
            guard !Task.isCancelled else { return }
            let sent = ContinuousClock.now
            await self?.refresh()
            for delay in Self.controlRereads {
                try? await Task.sleep(until: sent + delay, clock: .continuous)
                guard !Task.isCancelled else { return }
                await self?.refresh()
            }
        }
    }

    private func resolvePendingToggle(_ read: NowPlayingTrack?) -> NowPlayingTrack? {
        guard let pending = pendingToggle else { return read }
        let resolved = pending.resolve(read, at: .now)
        if !resolved.isPending { pendingToggle = nil }
        return resolved.track
    }

    /// Settings writes it from its own process; the next poll picks it up.
    private static var sourceChoice: NowPlayingSourceChoice {
        UserDefaults.standard.string(forKey: NowPlayingSourceChoice.key)
            .flatMap(NowPlayingSourceChoice.init(rawValue:)) ?? .automatic
    }

    private func isRunning(_ source: NowPlayingTrack.Source) -> Bool {
        guard let bundleIdentifier = source.bundleIdentifier else { return false }
        return !NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier)
            .isEmpty
    }

    /// Artwork follows the track, not the poll: the same song keeps its image across every read.
    private func loadArtwork(for track: NowPlayingTrack?) {
        guard let track else {
            artworkTask?.cancel()
            artworkKey = nil
            artwork = nil
            sourceIcon = nil
            return
        }
        let app = track.appBundleIdentifier ?? ""
        let key = "\(track.source.rawValue)/\(app)/\(track.title)/\(track.artist)/\(track.artworkData != nil)"
        guard key != artworkKey else { return }
        artworkKey = key
        artworkTask?.cancel()
        sourceIcon = appIcon(track.appBundleIdentifier)
        if let data = track.artworkData, let image = NSImage(data: data) {
            artwork = image
            return
        }
        guard let url = track.artworkURL else {
            artwork = sourceIcon
            sourceIcon = nil
            return
        }
        artwork = nil
        artworkTask = Task { [weak self] in
            let data = await Self.imageData(at: url)
            guard let self, !Task.isCancelled, self.artworkKey == key else { return }
            guard let image = data.flatMap(NSImage.init(data:)) else {
                // Forgetting the key lets the next poll try again rather than keep a blank tile.
                self.artworkKey = nil
                return
            }
            self.artwork = image
        }
    }

    private func appIcon(_ bundleIdentifier: String?) -> NSImage? {
        guard let bundleIdentifier,
            let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier)
        else { return nil }
        return NSWorkspace.shared.icon(forFile: url.path)
    }

    // MARK: - AppleScript

    /// The app's own icon and name are shown; only its state and track cross the boundary.
    private nonisolated static func read(_ source: NowPlayingTrack.Source) async -> NowPlayingTrack? {
        guard let output = await scriptOutput(readingScript(for: source)) else { return nil }
        let fields = output.components(separatedBy: "\u{1F}").map {
            $0.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        guard fields.count >= 6 else { return nil }
        let state = fields[0].lowercased()
        let title = fields[1]
        let artist = fields[2]
        guard !title.isEmpty, state != "stopped" else { return nil }
        let duration = (Double(fields[3]) ?? 0) / 1000
        let position = max(0, (Double(fields[4]) ?? 0) / 1000)
        return NowPlayingTrack(
            source: source, title: title, artist: artist, duration: duration,
            position: min(duration, position), isPlaying: state == "playing",
            artworkURL: URL(string: fields[5]))
    }

    private nonisolated static func run(
        _ command: String, on source: NowPlayingTrack.Source
    ) async {
        guard let name = source.scriptName else { return }
        _ = await scriptOutput(
            """
            if application "\(name)" is running then
                tell application "\(name)" to \(command)
            end if
            """)
    }

    /// Whole milliseconds, because a real's text follows the Mac's region (`245,5` in German).
    private nonisolated static func readingScript(for source: NowPlayingTrack.Source) -> String {
        let name = source.scriptName ?? ""
        let durationMilliseconds =
            source == .spotify ? "(trackDuration as integer)" : "((trackDuration * 1000) as integer)"
        let artwork =
            source == .spotify
            ? """
            try
                set foundLink to artwork url of current track
                if foundLink is not missing value then set artworkLink to foundLink
            end try
            """ : ""
        return """
            if application "\(name)" is running then
                tell application "\(name)"
                    set stateText to (player state as text)
                    set trackName to name of current track
                    set artistName to ""
                    try
                        set foundArtist to artist of current track
                        if foundArtist is not missing value then set artistName to foundArtist
                    end try
                    set trackDuration to duration of current track
                    set trackPosition to player position
                    set artworkLink to ""
                    \(artwork)
                    set separator to (ASCII character 31)
                    return stateText & separator & trackName & separator & artistName \
            & separator & (\(durationMilliseconds) as text) & separator \
            & (((trackPosition * 1000) as integer) as text) & separator & artworkLink
                end tell
            end if
            return ""
            """
    }

    /// One queue for every script: `NSAppleScript` is unsafe to run on two threads at once.
    private nonisolated static let scriptQueue = DispatchQueue(
        label: "Tinycast.NowPlaying.scripts", qos: .utility)

    private nonisolated static func scriptOutput(_ source: String) async -> String? {
        await withCheckedContinuation { continuation in
            scriptQueue.async {
                guard let script = NSAppleScript(source: source) else {
                    continuation.resume(returning: nil)
                    return
                }
                var error: NSDictionary?
                let result = script.executeAndReturnError(&error)
                continuation.resume(returning: error == nil ? result.stringValue : nil)
            }
        }
    }

    private nonisolated static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.urlCache = nil
        return URLSession(configuration: config)
    }()

    private nonisolated static func imageData(at url: URL) async -> Data? {
        var request = URLRequest(url: url, timeoutInterval: 15)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        guard let (data, response) = try? await session.data(for: request),
            let http = response as? HTTPURLResponse, http.statusCode == 200
        else { return nil }
        return data
    }
}
