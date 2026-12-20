import Foundation
import Testing

@testable import Tinycast

struct WeatherFeedTests {
    @Test func geocodingGivesThePlaceTheCityNames() throws {
        let data = Data(
            #"{"results":[{"name":"Berlin","latitude":52.52437,"longitude":13.41053}]}"#.utf8)
        let place = try #require(WeatherFeed.location(fromGeocoding: data))
        #expect(place.name == "Berlin")
        #expect(place.latitude == 52.52437)
        #expect(place.longitude == 13.41053)
        #expect(place.label == "Berlin")
    }

    @Test func aUSPlaceIsLabelledWithItsState() throws {
        let data = Data(
            #"{"results":[{"name":"Chicago","latitude":41.85,"longitude":-87.65,"admin1":"Illinois","country_code":"US"}]}"#
                .utf8)
        let place = try #require(WeatherFeed.location(fromGeocoding: data))
        #expect(place.name == "Chicago")
        #expect(place.label == "Chicago, IL")
    }

    @Test func aPlaceOutsideTheUSKeepsItsName() {
        #expect(WeatherPlaceLabel.label(name: "London", region: "England", country: "GB") == "London")
        #expect(WeatherPlaceLabel.label(name: "Springfield", region: nil, country: "US") == "Springfield")
    }

    @Test func aCityNobodyFoundIsNoPlace() {
        #expect(WeatherFeed.location(fromGeocoding: Data(#"{"results":[]}"#.utf8)) == nil)
        #expect(WeatherFeed.location(fromGeocoding: Data("{}".utf8)) == nil)
        #expect(WeatherFeed.location(fromGeocoding: Data("not json".utf8)) == nil)
    }

    @Test func aForecastCarriesNowTodayAndTheHours() throws {
        let snapshot = try #require(
            WeatherFeed.snapshot(fromForecast: Data(Self.forecast.utf8), city: "Berlin", now: Self.now))
        #expect(snapshot.city == "Berlin")
        #expect(snapshot.temperature == 0.9)
        #expect(snapshot.code == 3)
        #expect(snapshot.high == 3.2)
        #expect(snapshot.low == -0.1)
        #expect(snapshot.hours.map(\.code) == [3, 2, 71])
        #expect(snapshot.fetchedAt == Self.now)
    }

    @Test func aForecastWithoutDaylightReadsAsUnknown() throws {
        let snapshot = try #require(
            WeatherFeed.snapshot(fromForecast: Data(Self.forecast.utf8), city: "Berlin", now: Self.now))
        #expect(snapshot.isDay == nil)
        #expect(snapshot.hours.allSatisfy { $0.isDay == nil })
    }

    @Test func daylightComesWithNowAndEachHour() throws {
        let snapshot = try #require(
            WeatherFeed.snapshot(fromForecast: Data(Self.nightForecast.utf8), city: "Berlin", now: Self.now))
        #expect(snapshot.isDay == false)
        #expect(snapshot.hours.map(\.isDay) == [true, false, false])
    }

    @Test func theHoursAheadStartAfterTheReadTime() throws {
        let snapshot = try #require(
            WeatherFeed.snapshot(fromForecast: Data(Self.forecast.utf8), city: "Berlin", now: Self.now))
        let ahead = snapshot.comingHours(now: Self.readAt, limit: 1)
        #expect(ahead.map(\.code) == [2])
        #expect(snapshot.comingHours(now: Self.readAt, limit: 0).isEmpty)
        #expect(snapshot.comingHours(now: Date(timeIntervalSince1970: 1_800_000_000), limit: 3).isEmpty)
    }

    @Test func aTruncatedForecastIsNotASnapshot() {
        let short = """
            {"current":{"temperature_2m":1,"weather_code":0},
             "hourly":{"time":[1],"temperature_2m":[],"weather_code":[]},
             "daily":{"temperature_2m_max":[1],"temperature_2m_min":[0]}}
            """
        #expect(
            WeatherFeed.snapshot(fromForecast: Data(short.utf8), city: "Berlin", now: Self.now)
                == nil)
    }

    @Test func degreesFollowTheReadersUnit() {
        let snapshot = WeatherSnapshot(
            city: "Berlin", temperature: 0, code: 0, high: 0, low: 0, hours: [], fetchedAt: Self.now)
        #expect(snapshot.degrees(0, isFahrenheit: false) == 0)
        #expect(snapshot.degrees(100, isFahrenheit: false) == 100)
        #expect(snapshot.degrees(0, isFahrenheit: true) == 32)
        #expect(snapshot.degrees(100, isFahrenheit: true) == 212)
    }

    @Test(arguments: [(3, 0), (4, 0), (6, 3), (8, 5), (9, 5), (12, 7)])
    func onlyAHalfWidthCardHasRoomForHours(span: Int, expected: Int) {
        #expect(WeatherSnapshot.hourLimit(span: span) == expected)
    }

    @Test(arguments: [
        (0, "sun.max.fill"), (2, "cloud.sun.fill"), (3, "cloud.fill"), (48, "cloud.fog.fill"),
        (53, "cloud.drizzle.fill"), (63, "cloud.rain.fill"), (75, "cloud.snow.fill"),
        (82, "cloud.heavyrain.fill"), (95, "cloud.bolt.rain.fill"), (999, "cloud.fill"),
    ])
    func aCodeDrawsOneSymbol(code: Int, symbol: String) {
        #expect(WeatherCode.symbol(for: code) == symbol)
    }

    @Test(arguments: [
        (0, "moon.stars.fill"), (1, "moon.stars.fill"), (2, "cloud.moon.fill"), (3, "cloud.fill"),
        (63, "cloud.rain.fill"),
    ])
    func aClearNightDrawsTheMoon(code: Int, symbol: String) {
        #expect(WeatherCode.symbol(for: code, isDay: false) == symbol)
    }

    @Test(arguments: [
        ("America/New_York", "New York"), ("Europe/London", "London"),
        ("America/Argentina/Buenos_Aires", "Buenos Aires"), ("Asia/Tokyo", "Tokyo"),
    ])
    func aTimeZoneNamesItsCity(identifier: String, city: String) {
        #expect(TimeZoneCity.name(for: identifier) == city)
    }

    @Test(arguments: ["GMT", "UTC", "Etc/GMT+5", "Europe"])
    func aTimeZoneWithNoCityNamesNothing(identifier: String) {
        #expect(TimeZoneCity.name(for: identifier) == nil)
    }

    private static let now = Date(timeIntervalSince1970: 1_797_039_900)
    private static let readAt = Date(timeIntervalSince1970: 1_797_032_000)

    /// Open-Meteo's own field names, in the shape `timeformat=unixtime` answers with.
    private static let forecast = """
        {"utc_offset_seconds":3600,
         "current":{"time":1797039900,"temperature_2m":0.9,"weather_code":3},
         "hourly":{"time":[1797030000,1797033600,1797037200],
                   "temperature_2m":[2.1,1.8,1.1],"weather_code":[3,2,71]},
         "daily":{"time":[1797030000,1797116400],
                  "temperature_2m_max":[3.2,1.9],"temperature_2m_min":[-0.1,-0.2]}}
        """

    private static let nightForecast = """
        {"current":{"temperature_2m":0.9,"weather_code":0,"is_day":0},
         "hourly":{"time":[1797030000,1797033600,1797037200],
                   "temperature_2m":[2.1,1.8,1.1],"weather_code":[3,2,71],"is_day":[1,0,0]},
         "daily":{"temperature_2m_max":[3.2],"temperature_2m_min":[-0.1]}}
        """
}
