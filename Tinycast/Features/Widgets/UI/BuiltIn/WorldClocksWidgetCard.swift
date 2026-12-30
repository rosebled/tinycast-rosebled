import CalculatorEngine
import SwiftUI

/// The world clocks card: each visible city beside its time, columns as the span allows.
struct WorldClocksWidgetCard: View {
    let span: Int
    let height: CGFloat

    @Environment(WidgetCoordinator.self) private var widgets
    @Environment(AppCore.self) private var core
    @Environment(\.metrics) private var metrics
    @Environment(PaletteState.self) private var palette

    private struct City: Identifiable {
        let zone: TimeZone
        var id: String { zone.identifier }
    }

    /// Upstream's actions and pages for this card, at the row's span.
    private var cards: UpstreamWidgetCards { UpstreamWidgetCards(core: core) }

    var body: some View {
        BuiltInWidgetCard(height: height, onTap: { cards.activate(.worldClocks) }) {
            // Ticks only while the palette shows; hidden, the window stays ordered out but mounted.
            if palette.isVisible {
                TimelineView(.everyMinute) { context in
                    clocks(at: context.date)
                }
            } else {
                clocks(at: Date())
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(BuiltInWidget.worldClocks.title)
    }

    @ViewBuilder
    private func clocks(at now: Date) -> some View {
        let cities = cards.visible(widgets.layout.zones, for: .worldClocks, span: span)
            .compactMap { TimeZone(identifier: $0).map(City.init) }
        if cities.isEmpty {
            BuiltInWidgetMessage(title: BuiltInWidget.worldClocks.title, message: "No cities")
        } else {
            let rows = 3
            HStack(spacing: metrics.scaled(10)) {
                let starts = stride(from: cities.startIndex, to: cities.endIndex, by: rows)
                ForEach(Array(starts), id: \.self) { start in
                    if start > cities.startIndex {
                        Rectangle()
                            .fill(BuiltInWidgetStyle.rim)
                            .frame(width: 1)
                            .padding(.vertical, metrics.scaled(2))
                    }
                    VStack(alignment: .leading, spacing: metrics.scaled(2)) {
                        ForEach(cities[start...].prefix(rows)) { city in
                            row(city, now: now)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                }
            }
        }
    }

    private func row(_ city: City, now: Date) -> some View {
        let time = CalcTimeZone.clockString(now, zone: city.zone, calendar: .current)
        let name = CalcTimeZone.label(for: city.zone)
        let offset = CalcTimeZone.dayOffsetNote(
            at: now, from: .current, to: city.zone, calendar: .current)
        let help =
            [name, time, offset].compactMap { $0 }.filter { !$0.isEmpty }
            .joined(separator: " · ")
        // Each city copies its own time, as upstream's clock card does.
        return Button {
            widgets.copyTime(city.zone)
        } label: {
            rowLabel(name: name, time: time, offset: offset, city: city, now: now)
        }
        .buttonStyle(.plain)
        .help(help)
    }

    private func rowLabel(
        name: String, time: String, offset: String?, city: City, now: Date
    ) -> some View {
        HStack(spacing: metrics.scaled(6)) {
            Text(name)
                .font(.system(size: metrics.scaled(BuiltInWidgetStyle.caption)))
                .foregroundStyle(Theme.Colors.textSecondary)
                .lineLimit(1)
            Spacer(minLength: metrics.scaled(4))
            if span >= 6, offset?.isEmpty == false {
                Text(now, format: Date.FormatStyle(timeZone: city.zone).weekday(.abbreviated))
                    .font(.system(size: metrics.scaled(BuiltInWidgetStyle.detail)))
                    .foregroundStyle(Theme.Colors.textTertiary)
                    .lineLimit(1)
            }
            Text(time)
                .font(
                    .system(size: metrics.scaled(BuiltInWidgetStyle.caption), weight: .medium))
                .foregroundStyle(Theme.Colors.textPrimary)
                .monospacedDigit()
                .lineLimit(1)
                .fixedSize()
        }
        .contentShape(Rectangle())
    }
}
