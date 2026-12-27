import Foundation

extension Bundle {
    /// The name a bundle declares for itself; a blank display name reads as absent.
    var installedAppName: String {
        AppDisplayName.named(object(forInfoDictionaryKey: "CFBundleDisplayName"))
            ?? AppDisplayName.named(object(forInfoDictionaryKey: "CFBundleName"))
            ?? bundleURL.deletingPathExtension().lastPathComponent
    }
}
