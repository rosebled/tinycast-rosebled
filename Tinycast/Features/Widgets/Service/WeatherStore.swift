import Foundation

/// The weather card's feed: one place, cached half an hour, fetched only while its card shows.
@MainActor
@Observable
final class WeatherStore {
    private(set) var snapshot: WeatherSnapshot?

    @ObservationIgnored private let fileURL: URL
    @ObservationIgnored private var pump: Task<Void, Never>?
    /// Keyed by the city it came from, so a new time zone geocodes again.
    @ObservationIgnored private var location: (city: String, place: WeatherFeed.Location)?
    @ObservationIgnored private var fetchGeneration = 0

    private static let refreshInterval: TimeInterval = 30 * 60

    init(fileURL: URL = AppPaths.caches().appending(path: "weather.json")) {
        self.fileURL = fileURL
        try? FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        snapshot =
            (try? Data(contentsOf: fileURL))
            .flatMap { try? JSONDecoder().decode(WeatherSnapshot.self, from: $0) }
    }

    func start() {
        // Replace rather than bail: an exited loop leaves a non-nil task that would block restart.
        pump?.cancel()
        fetchGeneration &+= 1
        pump = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                await self.refreshIfStale()
                try? await Task.sleep(for: .seconds(Self.refreshInterval))
            }
        }
    }

    func stop() {
        pump?.cancel()
        pump = nil
        fetchGeneration &+= 1
    }

    /// A cache younger than the interval answers on its own, so showing the card stays instant.
    private func refreshIfStale() async {
        let city = TimeZoneCity.name(for: TimeZone.current.identifier)
        let moved = location.map { $0.city != city } ?? false
        if !moved, let snapshot, Date().timeIntervalSince(snapshot.fetchedAt) < Self.refreshInterval {
            return
        }
        await refresh()
    }

    /// A cancelled fetch may still be unwinding; the generation, not a busy flag, discards it.
    private func refresh() async {
        fetchGeneration &+= 1
        let generation = fetchGeneration
        guard let city = TimeZoneCity.name(for: TimeZone.current.identifier) else { return }
        let place: WeatherFeed.Location
        if let location, location.city == city {
            place = location.place
        } else if let found = await Self.geocode(city) {
            guard !Task.isCancelled, generation == fetchGeneration else { return }
            location = (city, found)
            place = found
        } else {
            return
        }
        guard !Task.isCancelled,
            let forecast = await Self.forecast(for: place, city: place.label),
            !Task.isCancelled, generation == fetchGeneration
        else { return }
        snapshot = forecast
        guard let data = try? JSONEncoder().encode(forecast) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }

    /// Cacheless, never `URLSession.shared`, so the snapshot on disk stays the only copy.
    private nonisolated static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.urlCache = nil
        return URLSession(configuration: config)
    }()

    private nonisolated static func geocode(_ city: String) async -> WeatherFeed.Location? {
        var components = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")
        components?.queryItems = [
            URLQueryItem(name: "name", value: city), URLQueryItem(name: "count", value: "1"),
        ]
        guard let url = components?.url, let data = await body(of: url) else { return nil }
        return WeatherFeed.location(fromGeocoding: data)
    }

    private nonisolated static func forecast(
        for place: WeatherFeed.Location, city: String
    ) async -> WeatherSnapshot? {
        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")
        components?.queryItems = [
            URLQueryItem(name: "latitude", value: String(place.latitude)),
            URLQueryItem(name: "longitude", value: String(place.longitude)),
            URLQueryItem(name: "current", value: "temperature_2m,weather_code,is_day"),
            URLQueryItem(name: "hourly", value: "temperature_2m,weather_code,is_day"),
            URLQueryItem(name: "daily", value: "temperature_2m_max,temperature_2m_min"),
            URLQueryItem(name: "timezone", value: "auto"),
            URLQueryItem(name: "forecast_days", value: "2"),
            URLQueryItem(name: "timeformat", value: "unixtime"),
        ]
        guard let url = components?.url, let data = await body(of: url) else { return nil }
        return WeatherFeed.snapshot(fromForecast: data, city: city, now: Date())
    }

    private nonisolated static func body(of url: URL) async -> Data? {
        let request = URLRequest(url: url, timeoutInterval: 20)
        guard let (data, response) = try? await session.data(for: request),
            let http = response as? HTTPURLResponse, http.statusCode == 200
        else { return nil }
        return data
    }
}
