import SwiftUI

/// The AI usage card: each reading's percent over its bar, more columns as the span grows.
struct AIUsageWidgetCard: View {
    let span: Int
    let height: CGFloat

    @Environment(WidgetCoordinator.self) private var widgets
    @Environment(AppCore.self) private var core
    @Environment(\.metrics) private var metrics

    /// Upstream's actions and pages for this card, at the row's span.
    private var cards: UpstreamWidgetCards { UpstreamWidgetCards(core: core) }

    var body: some View {
        BuiltInWidgetCard(height: height, onTap: { cards.activate(.aiUsage) }) {
            content
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(BuiltInWidget.aiUsage.title)
    }

    @ViewBuilder
    private var content: some View {
        let readings = cards.visible(widgets.usage, for: .aiUsage, span: span)
        if readings.isEmpty {
            BuiltInWidgetMessage(
                title: BuiltInWidget.aiUsage.title,
                message: "\(widgets.usageStatus.detail)")
        } else if readings.count == 1, let reading = readings.first {
            single(reading)
        } else if widgets.usage.count > 4 {  // the page was cut for rows, as upstream cuts it
            rows(readings)
        } else {
            columns(readings)
        }
    }

    /// One reading fills the card: its percent large, its window and reset beside it.
    private func single(_ reading: WidgetCoordinator.UsageReading) -> some View {
        let window = reading.window
        let reset = window.resetsAt.map { date in
            let time = PlanUsageFormat.resetTime(
                date, now: Date(), calendar: .current, locale: .current)
            return String(localized: "Resets \(time)")
        }
        let detailLine: String
        if span >= 6, let reset {
            detailLine = "\(window.title) · \(reset)"
        } else {
            detailLine = window.title
        }
        return VStack(alignment: .leading, spacing: metrics.scaled(3)) {
            HStack(alignment: .firstTextBaseline, spacing: metrics.scaled(6)) {
                Text(verbatim: percent(window))
                    .font(.system(size: metrics.scaled(BuiltInWidgetStyle.hero), weight: .semibold))
                    .foregroundStyle(tint(window))
                    .monospacedDigit()
                    .fixedSize()
                VStack(alignment: .leading, spacing: metrics.scaled(1)) {
                    Text(reading.provider.title)
                        .font(
                            .system(size: metrics.scaled(BuiltInWidgetStyle.caption), weight: .medium))
                        .foregroundStyle(Theme.Colors.textPrimary)
                        .lineLimit(1)
                    Text(detailLine)
                        .font(.system(size: metrics.scaled(BuiltInWidgetStyle.detail)))
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            bar(window)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .help(detail(reading))
    }

    /// Two to four readings, one column each, split by hairlines like the weather hours.
    private func columns(
        _ readings: ArraySlice<WidgetCoordinator.UsageReading>
    ) -> some View {
        HStack(spacing: metrics.scaled(10)) {
            ForEach(Array(readings.enumerated()), id: \.offset) { index, reading in
                if index > 0 {
                    Rectangle()
                        .fill(BuiltInWidgetStyle.rim)
                        .frame(width: 1)
                        .padding(.vertical, metrics.scaled(2))
                }
                column(reading)
            }
        }
    }

    private func column(_ reading: WidgetCoordinator.UsageReading) -> some View {
        let window = reading.window
        let reset = window.resetsAt.map { date in
            let time = PlanUsageFormat.resetTime(
                date, now: Date(), calendar: .current, locale: .current)
            return String(localized: "Resets \(time)")
        }
        return VStack(alignment: .leading, spacing: metrics.scaled(2)) {
            Text(verbatim: percent(window))
                .font(.system(size: metrics.scaled(BuiltInWidgetStyle.caption), weight: .semibold))
                .foregroundStyle(tint(window))
                .monospacedDigit()
                .lineLimit(1)
            bar(window)
            Text(verbatim: "\(reading.provider.title) · \(window.title)")
                .font(.system(size: metrics.scaled(BuiltInWidgetStyle.detail)))
                .foregroundStyle(Theme.Colors.textSecondary)
                .lineLimit(1)
            if span >= 9, let reset {
                Text(reset)
                    .font(.system(size: metrics.scaled(BuiltInWidgetStyle.detail)))
                    .foregroundStyle(Theme.Colors.textTertiary)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .help(detail(reading))
    }

    /// Past four readings the card rows them two to a column, brand first, as upstream does.
    private func rows(
        _ readings: ArraySlice<WidgetCoordinator.UsageReading>
    ) -> some View {
        let perColumn = 2
        return HStack(spacing: metrics.scaled(10)) {
            let starts = stride(from: readings.startIndex, to: readings.endIndex, by: perColumn)
            ForEach(Array(starts), id: \.self) { start in
                if start > readings.startIndex {
                    Rectangle()
                        .fill(BuiltInWidgetStyle.rim)
                        .frame(width: 1)
                        .padding(.vertical, metrics.scaled(2))
                }
                VStack(alignment: .leading, spacing: metrics.scaled(2)) {
                    ForEach(readings[start...].prefix(perColumn)) { reading in
                        row(reading)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
    }

    private func row(_ reading: WidgetCoordinator.UsageReading) -> some View {
        let window = reading.window
        return HStack(spacing: metrics.scaled(6)) {
            Image(reading.provider.brand.assetName)
                .resizable()
                .scaledToFit()
                .frame(width: metrics.scaled(12), height: metrics.scaled(12))
                .accessibilityHidden(true)
            Text(window.title)
                .font(.system(size: metrics.scaled(BuiltInWidgetStyle.detail)))
                .foregroundStyle(Theme.Colors.textSecondary)
                .lineLimit(1)
            Spacer(minLength: metrics.scaled(4))
            Text(verbatim: percent(window))
                .font(
                    .system(size: metrics.scaled(BuiltInWidgetStyle.caption), weight: .medium))
                .foregroundStyle(tint(window))
                .monospacedDigit()
                .lineLimit(1)
                .fixedSize()
        }
        .help(detail(reading))
    }

    private func percent(_ window: PlanUsage.Window) -> String {
        PlanUsageFormat.percent(window.usedPercent, locale: .current)
    }

    private func tint(_ window: PlanUsage.Window) -> Color {
        window.level == .normal ? Theme.Colors.textPrimary : window.level.tint
    }

    private func detail(_ reading: WidgetCoordinator.UsageReading) -> String {
        let reset = reading.window.resetsAt.map { date in
            let time = date.formatted(date: .abbreviated, time: .shortened)
            return String(localized: "Resets \(time)")
        }
        return [
            reading.provider.title, reading.window.title,
            String(localized: "\(percent(reading.window)) used"), reset, reading.status,
        ]
        .compactMap { $0 }.joined(separator: " · ")
    }

    private func bar(_ window: PlanUsage.Window) -> some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.Colors.textPrimary.opacity(0.14))
                Capsule().fill(tint(window))
                    .frame(width: proxy.size.width * min(max(window.fraction, 0), 1))
            }
        }
        .frame(height: metrics.scaled(4))
        .accessibilityHidden(true)
    }
}
