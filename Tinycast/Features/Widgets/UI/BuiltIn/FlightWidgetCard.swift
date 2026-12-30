import SwiftUI

/// The flight card: the route and its status, with more of either as the span grows.
struct FlightWidgetCard: View {
    let span: Int
    let height: CGFloat

    @Environment(WidgetCoordinator.self) private var widgets
    @Environment(AppCore.self) private var core
    @Environment(\.metrics) private var metrics
    @Environment(\.colorScheme) private var scheme

    /// Upstream's actions and pages for this card, at the row's span.
    private var cards: UpstreamWidgetCards { UpstreamWidgetCards(core: core) }

    var body: some View {
        BuiltInWidgetCard(height: height, onTap: { cards.activate(.flightTracker) }) {
            content
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(BuiltInWidget.flightTracker.title)
    }

    @ViewBuilder
    private var content: some View {
        if let flight = widgets.flight, let route = flight.result.route {
            let summary = FlightSummary(
                route: route, number: flight.number, now: flight.now,
                calendar: .current, locale: .current)
            Group {
                if span >= 8 {
                    wide(summary)
                } else {
                    compact(summary)
                }
            }
            .help(summary.description)
        } else {
            BuiltInWidgetMessage(
                title: BuiltInWidget.flightTracker.title,
                message: "\(widgets.flightStatus.detail)")
        }
    }

    /// Route over status; the number, the detail and the extra each need their span.
    private func compact(_ flight: FlightSummary) -> some View {
        VStack(alignment: .leading, spacing: metrics.scaled(3)) {
            HStack(spacing: metrics.scaled(6)) {
                Text(flight.origin)
                    .font(.system(size: metrics.scaled(16), weight: .semibold))
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .monospacedDigit()
                    .lineLimit(1)
                    .layoutPriority(1)
                Image(systemName: "airplane")
                    .font(.system(size: metrics.scaled(12)))
                    .foregroundStyle(Theme.Colors.textSecondary)
                Text(flight.destination)
                    .font(.system(size: metrics.scaled(16), weight: .semibold))
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .monospacedDigit()
                    .lineLimit(1)
                    .layoutPriority(1)
                Spacer(minLength: metrics.scaled(4))
                if span >= 4 {
                    Text(flight.number)
                        .font(
                            .system(size: metrics.scaled(BuiltInWidgetStyle.detail), weight: .medium))
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .lineLimit(1)
                }
            }
            HStack(spacing: metrics.scaled(4)) {
                status(flight)
                if span >= 4, let detail = flight.detail {
                    separator
                    Text(detail)
                        .font(.system(size: metrics.scaled(BuiltInWidgetStyle.caption)))
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .lineLimit(1)
                }
                if span >= 6, let extra = flight.extra {
                    separator
                    Text(extra)
                        .font(.system(size: metrics.scaled(BuiltInWidgetStyle.caption)))
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .lineLimit(1)
                }
                delay(flight)
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    /// Endpoints at the edges, progress or status between them; the widest cards add the gate.
    private func wide(_ flight: FlightSummary) -> some View {
        HStack(spacing: metrics.scaled(10)) {
            endpoint(flight.origin, time: flight.departure, alignment: .leading)
            VStack(spacing: metrics.scaled(3)) {
                if let progress = flight.progress {
                    progressBar(progress)
                } else if flight.phase.beforeDeparture, let location = flight.location {
                    Text(location)
                        .font(
                            .system(size: metrics.scaled(BuiltInWidgetStyle.caption), weight: .semibold))
                        .foregroundStyle(Theme.Colors.textPrimary)
                        .lineLimit(1)
                } else {
                    status(flight)
                }
                HStack(spacing: metrics.scaled(4)) {
                    Text(flight.number)
                        .font(
                            .system(size: metrics.scaled(BuiltInWidgetStyle.detail), weight: .medium))
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .monospacedDigit()
                        .lineLimit(1)
                    if flight.progress != nil {
                        separator
                        Text(flight.remaining ?? flight.status)
                            .font(
                                .system(
                                    size: metrics.scaled(BuiltInWidgetStyle.caption), weight: .medium))
                            .foregroundStyle(Theme.Colors.textPrimary)
                            .lineLimit(1)
                    } else if flight.phase.beforeDeparture, flight.location != nil {
                        separator
                        status(flight)
                    } else if let extra = flight.extra ?? flight.detail {
                        separator
                        Text(extra)
                            .font(.system(size: metrics.scaled(BuiltInWidgetStyle.caption)))
                            .foregroundStyle(Theme.Colors.textSecondary)
                            .lineLimit(1)
                    }
                    delay(flight)
                    if span >= 12, let gate = flight.gate {
                        separator
                        Text(gate)
                            .font(.system(size: metrics.scaled(BuiltInWidgetStyle.caption)))
                            .foregroundStyle(Theme.Colors.textSecondary)
                            .lineLimit(1)
                    }
                }
            }
            .frame(maxWidth: .infinity)
            endpoint(flight.destination, time: flight.arrival, alignment: .trailing)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func endpoint(
        _ code: String, time: String?, alignment: HorizontalAlignment
    ) -> some View {
        VStack(alignment: alignment, spacing: metrics.scaled(1)) {
            Text(code)
                .font(.system(size: metrics.scaled(16), weight: .semibold))
                .foregroundStyle(Theme.Colors.textPrimary)
                .monospacedDigit()
                .lineLimit(1)
            if let time {
                Text(time)
                    .font(.system(size: metrics.scaled(BuiltInWidgetStyle.detail)))
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .lineLimit(1)
            }
        }
        .fixedSize(horizontal: true, vertical: false)
    }

    private func status(_ flight: FlightSummary) -> some View {
        let alert = flight.phase == .cancelled || flight.phase == .delayed
        return Text(flight.status)
            .font(.system(size: metrics.scaled(BuiltInWidgetStyle.caption), weight: .semibold))
            .foregroundStyle(alert ? legible(flight.phase.tint) : Theme.Colors.textPrimary)
            .lineLimit(1)
            .layoutPriority(1)
    }

    private var separator: some View {
        Text(verbatim: "·")
            .font(.system(size: metrics.scaled(BuiltInWidgetStyle.caption)))
            .foregroundStyle(Theme.Colors.textTertiary)
    }

    @ViewBuilder
    private func delay(_ flight: FlightSummary) -> some View {
        if let delay = flight.delay {
            separator
            Text(delay)
                .font(
                    .system(size: metrics.scaled(BuiltInWidgetStyle.caption), weight: .medium))
                .foregroundStyle(legible(Theme.Colors.warning))
                .monospacedDigit()
                .lineLimit(1)
                .fixedSize()
        }
    }

    private func legible(_ tint: Color) -> Color {
        scheme == .light ? tint.mix(with: .primary, by: 0.34) : tint
    }

    private func progressBar(_ value: Double) -> some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.Colors.textPrimary.opacity(0.14))
                Capsule().fill(Theme.Colors.textPrimary)
                    .frame(width: proxy.size.width * min(max(value, 0), 1))
            }
        }
        .frame(height: metrics.scaled(3))
        .accessibilityHidden(true)
    }
}
