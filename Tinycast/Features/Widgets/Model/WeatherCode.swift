import Foundation

/// WMO weather codes as the symbol and the word the card draws.
enum WeatherCode {
    /// After dark a clear or partly cloudy sky draws the moon, not the sun.
    static func symbol(for code: Int, isDay: Bool = true) -> String {
        switch code {
        case 0, 1: isDay ? "sun.max.fill" : "moon.stars.fill"
        case 2: isDay ? "cloud.sun.fill" : "cloud.moon.fill"
        case 3: "cloud.fill"
        case 45, 48: "cloud.fog.fill"
        case 51, 53, 55: "cloud.drizzle.fill"
        case 56, 57, 66, 67: "cloud.sleet.fill"
        case 61, 63, 65: "cloud.rain.fill"
        case 71, 73, 75, 77, 85, 86: "cloud.snow.fill"
        case 80, 81, 82: "cloud.heavyrain.fill"
        case 95, 96, 99: "cloud.bolt.rain.fill"
        default: "cloud.fill"
        }
    }

    static func condition(for code: Int) -> LocalizedStringResource {
        switch code {
        case 0: LocalizedStringResource("weather-clear", defaultValue: "Clear")
        case 1: "Mostly Clear"
        case 2: "Partly Cloudy"
        case 45, 48: "Fog"
        case 51, 53, 55: "Drizzle"
        case 56, 57, 66, 67: "Freezing Rain"
        case 61, 63, 65: "Rain"
        case 71, 73, 75, 77, 85, 86: "Snow"
        case 80, 81, 82: "Showers"
        case 95, 96, 99: "Thunderstorms"
        default: "Cloudy"
        }
    }
}
