import Foundation

/// A card's last frame, drawn before any JavaScript runs, plus its refresh bookkeeping.
struct ExtensionWidgetSnapshot: Codable, Sendable, Equatable {
    /// The last settled frame; kept while a later run fails, as Raycast keeps the last display.
    var content: ExtensionWidgetContent?
    var error: String?
    var updatedAt: Date
    /// The extension build this frame came from, so an update discards it.
    var digest: String
    var lastRun: Date
    var consecutiveFailures: Int
}
