import Foundation

/// Which player the Now Playing card follows: any app through macOS, or one app over AppleScript.
enum NowPlayingSourceChoice: String, CaseIterable, Identifiable, Sendable {
    case automatic, spotify, music

    /// A plain default, like the fork's other settings, read by the main app on every poll.
    static let key = "rosebledNowPlayingSource"

    var id: Self { self }

    /// The scripted app this choice is pinned to; nil follows whatever is playing.
    var pinnedSource: NowPlayingTrack.Source? {
        switch self {
        case .automatic: nil
        case .spotify: .spotify
        case .music: .music
        }
    }

    var title: String {
        switch self {
        case .automatic: String(localized: "Any App")
        // App names macOS owns, never translated.
        case .spotify: "Spotify"
        case .music: "Music"
        }
    }
}
