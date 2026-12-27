import SwiftUI

/// Runs upstream's sources for the cards this row borrows from it (`BuiltInWidget.launcherWidget`),
/// as upstream's own row does while it shows: one shared sampler for CPU, memory and network, and the
/// plan monitor for AI Usage. `AppCore.startWidgetRowGlue()` drives it, so swapping the compact
/// strip for the expanded one never restarts a graph. Flight Tracker polls from the strip itself
/// (`UpstreamWidgetFlightFeed`), since a refresh restarts it. Each card's page is kept here too
/// (`UpstreamWidgetCards`), as upstream keeps its own row's.
@MainActor
@Observable
final class UpstreamWidgetFeed {
    var pages: [LauncherWidget: Int] = [:]
    @ObservationIgnored private var graphs: Set<LauncherWidget> = []
    @ObservationIgnored private var sampler: Task<Void, Never>?
    @ObservationIgnored private var usageVisible = false
    @ObservationIgnored private weak var widgets: WidgetCoordinator?

    func stop() {
        sampler?.cancel()
        sampler = nil
        graphs = []
        if usageVisible { widgets?.setUsageVisible(false) }
        usageVisible = false
    }

    func setActive(_ kinds: Set<LauncherWidget>, widgets: WidgetCoordinator) {
        self.widgets = widgets
        let graphs = kinds.filter(\.isGraph)
        if graphs != self.graphs {
            self.graphs = graphs
            sampler?.cancel()
            sampler = graphs.isEmpty ? nil : Task { await widgets.collect(graphs) }
        }
        let usage = kinds.contains(.aiUsage)
        if usage != usageVisible {
            usageVisible = usage
            widgets.setUsageVisible(usage)
        }
    }
}

/// Flight Tracker's polling, keyed on the flight and on a refresh, as upstream's row keys it.
struct UpstreamWidgetFlightFeed: ViewModifier {
    let placements: [WidgetPlacement]
    @Environment(WidgetCoordinator.self) private var widgets
    @Environment(PaletteState.self) private var palette

    func body(content: Content) -> some View {
        let tracks = palette.isVisible && placements.contains { $0.source.builtInWidget == .flightTracker }
        let number = tracks ? widgets.flightNumber : nil
        content.task(id: Load(number: number, revision: widgets.flightTracker.revision)) {
            if let number { await widgets.observeFlight(number, in: .launcher) }
        }
    }

    private struct Load: Equatable {
        let number: FlightNumber?
        let revision: Int
    }
}
