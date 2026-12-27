import Foundation

/// Owns the built-in cards' feeds: which cards are on screen, and what polls while they are.
@MainActor
@Observable
final class WidgetFeedCoordinator {
    let weather = WeatherStore()
    let nowPlaying = NowPlayingStore()
    @ObservationIgnored let upstream = UpstreamWidgetFeed()

    private var active: Set<BuiltInWidget> = []
    private var isVisible = false

    /// Idempotent: the strip reports the same state on every appearance change.
    func setActive(isVisible: Bool, widgets: [BuiltInWidget]) {
        let desired: Set<BuiltInWidget> = isVisible ? Set(widgets) : []
        guard isVisible != self.isVisible || desired != active else { return }
        self.isVisible = isVisible
        active = desired
        apply()
    }

    func stop() {
        upstream.stop()
        isVisible = false
        active = []
        apply()
    }

    private func apply() {
        guard isVisible else {
            weather.stop()
            nowPlaying.stop()
            return
        }
        if active.contains(.weather) {
            weather.start()
        } else {
            weather.stop()
        }
        if active.contains(.nowPlaying) {
            nowPlaying.start()
        } else {
            nowPlaying.stop()
        }
    }
}
