import Foundation

/// A manifest `widgets` entry, built to `widgets/<name>.js`.
struct ExtensionWidget: Sendable, Hashable, Identifiable {
    let name: String
    let title: String
    let description: String
    let icon: String?
    let intervalRaw: String?
    /// Parsed `interval`, clamped to the menu-bar floor; nil when the manifest sets no schedule.
    let interval: TimeInterval?
    let preferences: [ExtensionPreferenceSchema]

    /// Unique within its extension, like a command's.
    var id: String { name }

    init?(json: Any) {
        guard let dict = json as? [String: Any], let name = dict["name"] as? String else { return nil }
        self.name = name
        title = dict["title"] as? String ?? name
        description = dict["description"] as? String ?? ""
        icon = dict["icon"] as? String
        intervalRaw = dict["interval"] as? String
        interval = ExtensionRefreshPolicy.parse(
            intervalRaw, floor: ExtensionRefreshPolicy.menuBarMinimumInterval)
        preferences = (dict["preferences"] as? [Any] ?? [])
            .compactMap(ExtensionPreferenceSchema.init(json:))
    }
}
