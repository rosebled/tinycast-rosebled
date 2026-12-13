import Foundation

/// The calendar card's day: today while anything is left of it, else the next day that has events.
struct ScheduleAgenda: Sendable {
    struct Row: Identifiable, Sendable {
        let id: String
        let title: String
        let start: Date
        let isAllDay: Bool
        let isInProgress: Bool
        let color: MeetingEvent.CalendarColor?
    }

    /// Midnight of the day the rows belong to; nil when nothing is left in the fetched span.
    let day: Date?
    let rows: [Row]

    /// Header plus two rows is all the strip's card height holds, so a day pages two rows at a time.
    static let pageSize = 2

    /// The rows in pages of `pageSize`, the last one possibly short.
    static func pages(of rows: [Row]) -> [[Row]] {
        stride(from: 0, to: rows.count, by: pageSize).map {
            Array(rows[$0..<min($0 + pageSize, rows.count)])
        }
    }

    /// A card at least half the row shows a second day, the next with events, on its right half.
    static func dayCount(span: Int) -> Int { span >= 6 ? 2 : 1 }

    /// Up to `count` days, each the next with events after the one before it.
    static func days(
        from events: [MeetingEvent], now: Date, calendar: Calendar, limit: Int, count: Int
    ) -> [Self] {
        var days: [Self] = []
        var cursor = now
        while days.count < count {
            let agenda = upcoming(
                from: events, after: cursor, now: now, calendar: calendar, limit: limit)
            guard let day = agenda.day, !agenda.rows.isEmpty,
                let next = calendar.date(byAdding: .day, value: 1, to: day)
            else { break }
            days.append(agenda)
            cursor = next
        }
        return days
    }

    /// The day's events still to come, all-day ones first, then in start order.
    static func upcoming(
        from events: [MeetingEvent], now: Date, calendar: Calendar, limit: Int
    ) -> Self {
        upcoming(from: events, after: now, now: now, calendar: calendar, limit: limit)
    }

    /// Searches from `cursor` (midnight of a later day for a second column) but marks
    /// "in progress" against the real `now`, so a future day never says "Now".
    private static func upcoming(
        from events: [MeetingEvent], after cursor: Date, now: Date, calendar: Calendar, limit: Int
    ) -> Self {
        guard limit > 0 else { return Self(day: nil, rows: []) }
        let open = events.filter { !$0.isDeclined && $0.end > cursor }
        let today = open.filter {
            $0.isInProgress(now: cursor) || calendar.isDate($0.start, inSameDayAs: cursor)
        }
        let chosen: [MeetingEvent]
        let day: Date
        if !today.isEmpty {
            chosen = today
            day = calendar.startOfDay(for: cursor)
        } else if let next = open.min(by: { $0.start < $1.start }) {
            day = calendar.startOfDay(for: next.start)
            chosen = open.filter { calendar.isDate($0.start, inSameDayAs: day) }
        } else {
            return Self(day: nil, rows: [])
        }
        let rows =
            chosen
            .sorted { ($0.isAllDay ? 0 : 1, $0.start) < ($1.isAllDay ? 0 : 1, $1.start) }
            .prefix(limit)
            .map {
                Row(
                    id: $0.id, title: $0.title, start: $0.start, isAllDay: $0.isAllDay,
                    isInProgress: !$0.isAllDay && $0.isInProgress(now: now),
                    color: $0.calendarColor)
            }
        return Self(day: day, rows: Array(rows))
    }
}
