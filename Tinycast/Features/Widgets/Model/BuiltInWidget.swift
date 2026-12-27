import Foundation

/// A card Tinycast draws itself, rather than one an extension supplies.
enum BuiltInWidget: String, Codable, Sendable, CaseIterable, Identifiable {
    case schedule, note, currency, weather, nowPlaying

    var id: Self { self }

    var title: String {
        switch self {
        case .schedule: String(localized: "Calendar")
        case .note: String(localized: "Note")
        case .currency: String(localized: "Currency")
        case .weather: String(localized: "Weather")
        case .nowPlaying: String(localized: "Now Playing")
        }
    }

    /// The manager's gallery labels each card with this, as an extension's shows its icon.
    var symbol: String {
        switch self {
        case .schedule: "calendar"
        case .note: "note.text"
        case .currency: "dollarsign.circle.fill"
        case .weather: "cloud.sun.fill"
        case .nowPlaying: "music.note"
        }
    }

    /// The Settings row's second line: what the card would show.
    var subtitle: String {
        switch self {
        case .schedule: String(localized: "The rest of today, or your next day with events.")
        case .note: String(localized: "The note that is open.")
        case .currency: String(localized: "Rates for a few currencies.")
        case .weather: String(localized: "The forecast for your city.")
        case .nowPlaying: String(localized: "What is playing on your Mac.")
        }
    }
}
