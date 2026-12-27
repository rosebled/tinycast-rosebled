import Foundation

/// The Raycast runtime's consent, seeded once from the legacy `extensionsEnabled` value.
enum RaycastConsent {
    private static let seededKey = "raycastExtensionsEnabledSeeded"

    /// Copies the legacy switch on first read only; the marker stops every later re-copy.
    static func seededValue(in defaults: UserDefaults) -> Bool {
        let key = AppSettingsKey.raycastExtensionsEnabled.rawValue
        if defaults.object(forKey: seededKey) != nil {
            return defaults.bool(forKey: key)
        }
        let seeded = defaults.bool(forKey: AppSettingsKey.extensionsEnabled.rawValue)
        defaults.set(seeded, forKey: key)
        defaults.set(true, forKey: seededKey)
        return seeded
    }
}
