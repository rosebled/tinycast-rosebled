import SwiftUI

/// The calendar card, Raycast's shape: the day as a header, then its events with their times; a wide
/// card adds the next day with events on its right half.
struct ScheduleWidgetCard: View {
    let span: Int
    let height: CGFloat

    @Environment(AppCore.self) private var core
    @Environment(CalendarStore.self) private var calendarStore
    @Environment(AppSettings.self) private var settings
    @Environment(MeetingClock.self) private var clock
    @Environment(\.metrics) private var metrics

    var body: some View {
        BuiltInWidgetCard(height: height, onTap: open) {
            content
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(BuiltInWidget.schedule.title)
    }

    @ViewBuilder
    private var content: some View {
        if !settings.calendarEnabled {
            BuiltInWidgetMessage(title: BuiltInWidget.schedule.title, message: "Calendar is off")
        } else if calendarStore.access != .granted {
            BuiltInWidgetMessage(
                title: BuiltInWidget.schedule.title, message: "Calendar access is off")
        } else {
            agenda
        }
    }

    @ViewBuilder
    private var agenda: some View {
        let days = ScheduleAgenda.days(
            from: calendarStore.events, now: clock.now, calendar: .current,
            limit: .max, count: ScheduleAgenda.dayCount(span: span))
        if !days.isEmpty {
            HStack(spacing: metrics.scaled(10)) {
                ForEach(Array(days.enumerated()), id: \.offset) { index, agenda in
                    if index > 0 {
                        Rectangle()
                            .fill(BuiltInWidgetStyle.rim)
                            .frame(width: 1)
                            .padding(.vertical, metrics.scaled(2))
                    }
                    dayColumn(agenda)
                }
            }
        } else {
            BuiltInWidgetMessage(
                title: BuiltInWidget.schedule.title, message: "No upcoming events")
        }
    }

    /// One day: its header held still, then its rows paged two at a time; each column takes an
    /// equal share of the card.
    private func dayColumn(_ agenda: ScheduleAgenda) -> some View {
        // Three 11 pt lines fill the card's 44 pt, so the gaps stay at one point.
        VStack(alignment: .leading, spacing: metrics.scaled(1)) {
            if let day = agenda.day { header(day) }
            ScheduleRowPager(pages: ScheduleAgenda.pages(of: agenda.rows)) { row($0) }
                // A new day starts back on its first page.
                .id(agenda.day)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func header(_ day: Date) -> some View {
        HStack(spacing: metrics.scaled(4)) {
            Text(dayName(day))
                .font(.system(size: metrics.scaled(BuiltInWidgetStyle.caption), weight: .semibold))
                .foregroundStyle(Theme.Colors.textSecondary)
            Text(day, format: .dateTime.month(.abbreviated).day())
                .font(.system(size: metrics.scaled(BuiltInWidgetStyle.caption)))
                .foregroundStyle(Theme.Colors.textTertiary)
        }
        .lineLimit(1)
    }

    private func row(_ row: ScheduleAgenda.Row) -> some View {
        HStack(spacing: metrics.scaled(6)) {
            Capsule()
                .fill(dotColor(row.color))
                .frame(width: metrics.scaled(3), height: metrics.scaled(11))
            Text(row.title)
                .font(.system(size: metrics.scaled(BuiltInWidgetStyle.title), weight: .semibold))
                .foregroundStyle(Theme.Colors.textPrimary)
                .lineLimit(1)
            Spacer(minLength: metrics.scaled(4))
            time(row)
                .font(.system(size: metrics.scaled(BuiltInWidgetStyle.detail)))
                .foregroundStyle(
                    row.isInProgress ? Theme.Colors.textSecondary : Theme.Colors.textTertiary)
                .monospacedDigit()
                .lineLimit(1)
                .fixedSize()
        }
    }

    @ViewBuilder
    private func time(_ row: ScheduleAgenda.Row) -> some View {
        if row.isAllDay {
            Text("All day")
        } else if row.isInProgress {
            Text("Now")
        } else {
            Text(row.start, format: .dateTime.hour().minute())
        }
    }

    private func dayName(_ day: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(day) { return String(localized: "Today") }
        if calendar.isDateInTomorrow(day) { return String(localized: "Tomorrow") }
        return day.formatted(.dateTime.weekday(.wide))
    }

    private func dotColor(_ color: MeetingEvent.CalendarColor?) -> Color {
        guard let color else { return Theme.Colors.textTertiary }
        return Color(.sRGB, red: color.red, green: color.green, blue: color.blue)
    }

    private func open() {
        guard settings.calendarEnabled, calendarStore.access == .granted else {
            core.settingsCoordinator.showSettings(tab: .calendar)
            return
        }
        core.calendarCoordinator.showSchedule()
    }
}
