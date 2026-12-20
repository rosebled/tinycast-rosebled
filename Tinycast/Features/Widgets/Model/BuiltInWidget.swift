import Foundation

/// A card Tinycast draws itself, rather than one an extension supplies.
enum BuiltInWidget: String, Codable, Sendable, CaseIterable, Identifiable {
    case schedule, note, currency, weather, nowPlaying
    /// Upstream's cards, drawn in this row's style from upstream's own sources (`launcherWidget`).
    case worldClocks, flightTracker, aiUsage, chatSessions, cpu, memory, network

    var id: Self { self }

    /// The upstream card behind this one, whose data and actions `WidgetCoordinator` supplies.
    var launcherWidget: LauncherWidget? {
        switch self {
        case .schedule, .note, .currency, .weather, .nowPlaying: nil
        case .worldClocks: .worldClocks
        case .flightTracker: .flightTracker
        case .aiUsage: .aiUsage
        case .chatSessions: .chatSessions
        case .cpu: .cpu
        case .memory: .memory
        case .network: .network
        }
    }

    var title: String {
        if let launcherWidget { return launcherWidget.title }
        switch self {
        case .schedule: return String(localized: "Calendar")
        case .note: return String(localized: "Note")
        case .currency: return String(localized: "Currency")
        case .weather: return String(localized: "Weather")
        default: return String(localized: "Now Playing")
        }
    }

    /// The manager's gallery labels each card with this, as an extension's shows its icon.
    var symbol: String {
        if let launcherWidget { return launcherWidget.symbol }
        switch self {
        case .schedule: return "calendar"
        case .note: return "note.text"
        case .currency: return "dollarsign.circle.fill"
        case .weather: return "cloud.sun.fill"
        default: return "music.note"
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
        case .worldClocks: String(localized: "The time in the cities you choose.")
        case .flightTracker: String(localized: "Where a flight is, by its number.")
        case .aiUsage: String(localized: "How much of your AI plans you have used.")
        case .chatSessions: String(localized: "Your recent AI chats.")
        case .cpu: String(localized: "How busy your Mac's processor is.")
        case .memory: String(localized: "How much memory is in use.")
        case .network: String(localized: "Download and upload speed.")
        }
    }
}
