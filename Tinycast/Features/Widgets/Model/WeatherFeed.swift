import Foundation

/// Reads Open-Meteo's geocoding and forecast replies; pure, so a fixture is the whole test.
enum WeatherFeed {
    struct Location: Equatable, Sendable {
        let latitude: Double
        let longitude: Double
        let name: String
        /// What the card shows, which can say more than the name the search matched.
        let label: String
    }

    static func location(fromGeocoding data: Data) -> Location? {
        guard let reply = try? JSONDecoder().decode(Geocoding.self, from: data),
            let first = reply.results?.first, !first.name.isEmpty
        else { return nil }
        let label = WeatherPlaceLabel.label(
            name: first.name, region: first.region, country: first.country)
        return Location(
            latitude: first.latitude, longitude: first.longitude, name: first.name, label: label)
    }

    /// The forecast's own `utc_offset_seconds` is not needed: unixtime replies are absolute.
    static func snapshot(fromForecast data: Data, city: String, now: Date) -> WeatherSnapshot? {
        guard let reply = try? JSONDecoder().decode(Forecast.self, from: data),
            reply.hourly.time.count == reply.hourly.temperature.count,
            reply.hourly.time.count == reply.hourly.code.count,
            let high = reply.daily.maximum.first, let low = reply.daily.minimum.first
        else { return nil }
        let daylight = reply.hourly.isDay.flatMap { $0.count == reply.hourly.time.count ? $0 : nil }
        let hours = zip(zip(reply.hourly.time, reply.hourly.temperature), reply.hourly.code)
            .enumerated()
            .map { index, entry in
                WeatherSnapshot.Hour(
                    time: Date(timeIntervalSince1970: TimeInterval(entry.0.0)),
                    temperature: entry.0.1, code: entry.1, isDay: daylight.map { $0[index] != 0 })
            }
        return WeatherSnapshot(
            city: city, temperature: reply.current.temperature, code: reply.current.code,
            isDay: reply.current.isDay.map { $0 != 0 }, high: high, low: low, hours: hours,
            fetchedAt: now)
    }

    private struct Geocoding: Decodable {
        struct Result: Decodable {
            let name: String
            let latitude: Double
            let longitude: Double
            let region: String?
            let country: String?

            enum CodingKeys: String, CodingKey {
                case name, latitude, longitude
                case region = "admin1"
                case country = "country_code"
            }
        }

        let results: [Result]?
    }

    private struct Forecast: Decodable {
        struct Current: Decodable {
            let temperature: Double
            let code: Int
            let isDay: Int?

            enum CodingKeys: String, CodingKey {
                case temperature = "temperature_2m"
                case code = "weather_code"
                case isDay = "is_day"
            }
        }

        struct Hourly: Decodable {
            let time: [Int]
            let temperature: [Double]
            let code: [Int]
            let isDay: [Int]?

            enum CodingKeys: String, CodingKey {
                case time
                case temperature = "temperature_2m"
                case code = "weather_code"
                case isDay = "is_day"
            }
        }

        struct Daily: Decodable {
            let maximum: [Double]
            let minimum: [Double]

            enum CodingKeys: String, CodingKey {
                case maximum = "temperature_2m_max"
                case minimum = "temperature_2m_min"
            }
        }

        let current: Current
        let hourly: Hourly
        let daily: Daily
    }
}
