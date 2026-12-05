import Foundation

/// tinycast-rosebled: the fork's `roseblud*` defaults, moved to `rosebled*` on the first launch after
/// the rename, so a user's picks survive it.
enum RosebledDefaultsMigration {
    /// New key ← the key builds before the rename wrote.
    private static let renamed: [String: String] = [
        "rosebledDictationEngine": "rosebludDictationEngine",
        "rosebledDictationLiveTranscript": "rosebludDictationLiveTranscript",
        "rosebledFallbackTerminal": "rosebludFallbackTerminal",
        "rosebledSearchBarEmoji": "rosebludSearchBarEmoji",
        "rosebledSearchBarIcon": "rosebludSearchBarIcon",
        "rosebledSearchTextSize": "rosebludSearchTextSize",
        "rosebledUpdateChannel": "rosebludUpdateChannel",
    ]

    /// An old value fills only an unset new key, so a `rosebled*` value already written wins.
    static func run(in defaults: UserDefaults = .standard) {
        for (new, old) in renamed {
            if defaults.object(forKey: new) == nil, let value = defaults.object(forKey: old) {
                defaults.set(value, forKey: new)
            }
            defaults.removeObject(forKey: old)
        }
    }
}
