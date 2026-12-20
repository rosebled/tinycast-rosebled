import Foundation

/// The place a time zone is named after, which is the only name Tinycast has without asking.
enum TimeZoneCity {
    static func name(for identifier: String) -> String? {
        let parts = identifier.split(separator: "/")
        guard parts.count >= 2, parts[0] != "Etc", let city = parts.last else { return nil }
        let name = city.replacingOccurrences(of: "_", with: " ")
        return name.isEmpty ? nil : name
    }
}
