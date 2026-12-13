import SwiftUI

/// The weather card, Raycast's shape: the reading and the place, then, when wide, the hours ahead.
struct WeatherWidgetCard: View {
    let span: Int
    let height: CGFloat

    @Environment(WeatherStore.self) private var weather
    @Environment(\.metrics) private var metrics

    private var isFahrenheit: Bool { Locale.current.measurementSystem == .us }

    var body: some View {
        BuiltInWidgetCard(height: height) {
            content
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(BuiltInWidget.weather.title)
    }

    @ViewBuilder
    private var content: some View {
        if let snapshot = weather.snapshot {
            forecast(snapshot)
        } else {
            BuiltInWidgetMessage(title: BuiltInWidget.weather.title, message: "No weather yet")
        }
    }

    /// The reading fills a narrow card; a wide one gives it the room left beside the hours.
    @ViewBuilder
    private func forecast(_ snapshot: WeatherSnapshot) -> some View {
        let limit = WeatherSnapshot.hourLimit(span: span)
        if limit > 0 {
            HStack(spacing: metrics.scaled(10)) {
                reading(snapshot)
                Rectangle()
                    .fill(BuiltInWidgetStyle.rim)
                    .frame(width: 1)
                    .padding(.vertical, metrics.scaled(2))
                hours(snapshot, limit: limit)
            }
        } else {
            reading(snapshot)
        }
    }

    /// Temperature over place on the left, condition over today's range on the right.
    private func reading(_ snapshot: WeatherSnapshot) -> some View {
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: metrics.scaled(6)) {
                Text(verbatim: "\(degrees(snapshot.temperature))°")
                    .font(.system(size: metrics.scaled(BuiltInWidgetStyle.hero), weight: .semibold))
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .monospacedDigit()
                    .fixedSize()
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: metrics.scaled(2)) {
                    symbol(snapshot.code, isDay: snapshot.isDay, size: 11)
                    Text(WeatherCode.condition(for: snapshot.code))
                        .font(.system(size: metrics.scaled(BuiltInWidgetStyle.caption), weight: .medium))
                        .foregroundStyle(Theme.Colors.textPrimary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            HStack(spacing: metrics.scaled(6)) {
                Text(snapshot.city)
                    .font(.system(size: metrics.scaled(BuiltInWidgetStyle.caption), weight: .medium))
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .lineLimit(1)
                Spacer(minLength: 0)
                Text(highLow(snapshot))
                    .font(.system(size: metrics.scaled(BuiltInWidgetStyle.caption)))
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .monospacedDigit()
                    .lineLimit(1)
                    .fixedSize()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// Now first, then the hours ahead, each its time over its sky over its temperature.
    private func hours(_ snapshot: WeatherSnapshot, limit: Int) -> some View {
        let now = WeatherSnapshot.Hour(
            time: snapshot.fetchedAt, temperature: snapshot.temperature, code: snapshot.code,
            isDay: snapshot.isDay)
        let ahead = snapshot.comingHours(now: Date(), limit: limit - 1)
        return HStack(spacing: metrics.scaled(4)) {
            hourColumn(Text("Now"), hour: now)
            ForEach(ahead) { hour in
                hourColumn(Text(hour.time, format: .dateTime.hour()), hour: hour)
            }
        }
        .fixedSize(horizontal: true, vertical: false)
    }

    private func hourColumn(_ label: Text, hour: WeatherSnapshot.Hour) -> some View {
        VStack(spacing: 0) {
            label
                .font(.system(size: metrics.scaled(BuiltInWidgetStyle.hour), weight: .medium))
                .foregroundStyle(Theme.Colors.textSecondary)
                .lineLimit(1)
                .fixedSize()
            Spacer(minLength: 0)
            symbol(hour.code, isDay: hour.isDay, size: 11)
            Spacer(minLength: 0)
            Text(verbatim: "\(degrees(hour.temperature))")
                .font(.system(size: metrics.scaled(BuiltInWidgetStyle.caption), weight: .medium))
                .foregroundStyle(Theme.Colors.textPrimary)
                .monospacedDigit()
        }
        // A floor, not a width: a longer translation of "Now" widens its column instead of clipping.
        .frame(minWidth: metrics.scaled(BuiltInWidgetStyle.hourColumn))
    }

    /// One ink, like the text beside it, as Raycast draws its sky glyphs.
    private func symbol(_ code: Int, isDay: Bool?, size: CGFloat) -> some View {
        Image(systemName: WeatherCode.symbol(for: code, isDay: isDay ?? true))
            .font(.system(size: metrics.scaled(size)))
            .foregroundStyle(Theme.Colors.textPrimary)
            .frame(height: metrics.scaled(13))
    }

    private func degrees(_ celsius: Double) -> Int {
        weather.snapshot?.degrees(celsius, isFahrenheit: isFahrenheit)
            ?? Int(celsius.rounded())
    }

    private func highLow(_ snapshot: WeatherSnapshot) -> String {
        let high = snapshot.degrees(snapshot.high, isFahrenheit: isFahrenheit)
        let low = snapshot.degrees(snapshot.low, isFahrenheit: isFahrenheit)
        return String(localized: "H:\(high)° L:\(low)°")
    }
}
