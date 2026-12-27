import Foundation

/// What the now-playing card draws, as macOS's Now Playing or one scripted media app reports it.
struct NowPlayingTrack: Equatable, Sendable {
    enum Source: String, Codable, Sendable {
        /// macOS's Now Playing, read through the bridge helper: whatever app is playing.
        case system
        case spotify, music

        /// The scripted app's bundle; nil for the system source, whose app changes per track.
        var bundleIdentifier: String? {
            switch self {
            case .system: nil
            case .spotify: "com.spotify.client"
            case .music: "com.apple.Music"
            }
        }

        /// The app's own name, which macOS owns and Tinycast never translates.
        var scriptName: String? {
            switch self {
            case .system: nil
            case .spotify: "Spotify"
            case .music: "Music"
            }
        }
    }

    let source: Source
    let title: String
    let artist: String
    let duration: TimeInterval
    let position: TimeInterval
    let isPlaying: Bool
    let artworkURL: URL?
    let artworkData: Data?
    /// The app actually playing, for its icon when the track has no artwork.
    let appBundleIdentifier: String?

    init(
        source: Source, title: String, artist: String, duration: TimeInterval,
        position: TimeInterval, isPlaying: Bool, artworkURL: URL? = nil, artworkData: Data? = nil,
        appBundleIdentifier: String? = nil
    ) {
        self.source = source
        self.title = title
        self.artist = artist
        self.duration = duration
        self.position = position
        self.isPlaying = isPlaying
        self.artworkURL = artworkURL
        self.artworkData = artworkData
        self.appBundleIdentifier = appBundleIdentifier ?? source.bundleIdentifier
    }

    /// A playing app answers before a paused one, and Spotify breaks a tie between two playing.
    static func preferred(spotify: NowPlayingTrack?, music: NowPlayingTrack?) -> NowPlayingTrack? {
        if let spotify, spotify.isPlaying { return spotify }
        if let music, music.isPlaying { return music }
        return spotify ?? music
    }
}

/// One answer from the bridge helper: a track, nothing playing, or output it could not have meant.
enum NowPlayingSystemReading: Equatable, Sendable {
    case track(NowPlayingTrack)
    case nothing
    case unreadable

    /// A track claiming to play long past its end has stalled; a few seconds cover a late stamp.
    private static let stallSlack: TimeInterval = 5

    static func parse(_ output: Data, now: Date) -> Self {
        let text = String(decoding: output, as: UTF8.self)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if text == "null" { return .nothing }
        guard let object = try? JSONSerialization.jsonObject(with: Data(text.utf8)),
            let payload = object as? [String: Any],
            let title = payload["title"] as? String, !title.isEmpty
        else { return .unreadable }
        let duration = max(0, (payload["duration"] as? Double) ?? 0)
        let elapsed = max(0, (payload["elapsed"] as? Double) ?? 0)
        let rate = (payload["rate"] as? Double) ?? 0
        let reportsPlaying = (payload["playing"] as? Bool) ?? false
        var position = elapsed
        if reportsPlaying, rate > 0, let stamp = payload["timestamp"] as? Double {
            position += max(0, now.timeIntervalSince1970 - stamp) * rate
        }
        let stalled = duration > 0 && position > duration + stallSlack
        let artwork = (payload["artwork"] as? String).flatMap { Data(base64Encoded: $0) }
        return .track(
            NowPlayingTrack(
                source: .system, title: title, artist: (payload["artist"] as? String) ?? "",
                duration: duration, position: duration > 0 ? min(duration, position) : position,
                isPlaying: reportsPlaying && !stalled, artworkData: artwork,
                appBundleIdentifier: payload["bundleIdentifier"] as? String))
    }
}

extension NowPlayingTrack {
    /// The same track in the other play state, drawn the moment the card's button is clicked.
    func playing(_ isPlaying: Bool) -> NowPlayingTrack {
        NowPlayingTrack(
            source: source, title: title, artist: artist, duration: duration, position: position,
            isPlaying: isPlaying, artworkURL: artworkURL, artworkData: artworkData,
            appBundleIdentifier: appBundleIdentifier)
    }
}

/// A shown play/pause click, held since reads lag it, or a double click's first half.
struct NowPlayingPendingToggle: Equatable, Sendable {
    let title: String
    let artist: String
    let app: String?
    let isPlaying: Bool
    let until: ContinuousClock.Instant

    init(after track: NowPlayingTrack, until: ContinuousClock.Instant) {
        title = track.title
        artist = track.artist
        app = track.appBundleIdentifier
        isPlaying = !track.isPlaying
        self.until = until
    }

    /// What to draw for `read`, and whether the hold still applies to later reads.
    func resolve(
        _ read: NowPlayingTrack?, at now: ContinuousClock.Instant
    ) -> (track: NowPlayingTrack?, isPending: Bool) {
        guard now < until, let read, read.title == title, read.artist == artist,
            read.appBundleIdentifier == app
        else { return (read, false) }
        return (read.isPlaying == isPlaying ? read : read.playing(isPlaying), true)
    }
}
