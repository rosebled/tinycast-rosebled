import Foundation

/// One forecast as the card draws it: now, today's range and the hours ahead, all in Celsius.
struct WeatherSnapshot: Codable, Equatable, Sendable {
    struct Hour: Codable, Equatable, Sendable, Identifiable {
        let time: Date
        let temperature: Double
        let code: Int
        /// Nil in a cache written before the feed asked for it, which reads as daytime.
        var isDay: Bool?

        var id: Date { time }
    }

    let city: String
    let temperature: Double
    let code: Int
    var isDay: Bool?
    let high: Double
    let low: Double
    let hours: [Hour]
    let fetchedAt: Date

    /// Only a card at least half the row has room for hours.
    static func hourLimit(span: Int) -> Int {
        switch span {
        case 12...: 7
        case 8...: 5
        case 6...: 3
        default: 0
        }
    }

    /// The hours still ahead, from the first one whose slot has not started.
    func comingHours(now: Date, limit: Int) -> [Hour] {
        guard limit > 0 else { return [] }
        return Array(hours.lazy.filter { $0.time > now }.prefix(limit))
    }

    func degrees(_ celsius: Double, isFahrenheit: Bool) -> Int {
        Int((isFahrenheit ? celsius * 9 / 5 + 32 : celsius).rounded())
    }
}
