import Foundation
import Testing

@testable import Tinycast

struct ScheduleAgendaTests {
    @Test func todayHoldsWhatIsOnNowAndWhatComesNext() {
        let agenda = ScheduleAgenda.upcoming(
            from: [Self.ongoing, Self.later, Self.earlier], now: Self.now,
            calendar: Self.calendar, limit: 3)
        #expect(agenda.day == Self.calendar.startOfDay(for: Self.now))
        #expect(agenda.rows.map(\.title) == ["Stand-up", "Design review"])
        #expect(agenda.rows.map(\.isInProgress) == [true, false])
    }

    @Test func anAllDayEventLeadsTheDay() {
        let agenda = ScheduleAgenda.upcoming(
            from: [Self.later, Self.allDay], now: Self.now, calendar: Self.calendar, limit: 3)
        #expect(agenda.rows.map(\.title) == ["Holiday", "Design review"])
        #expect(agenda.rows.map(\.isAllDay) == [true, false])
        #expect(agenda.rows.map(\.isInProgress) == [false, false])
    }

    @Test func aDeclinedOrFinishedEventIsNotOnTheCard() {
        let agenda = ScheduleAgenda.upcoming(
            from: [Self.declined, Self.finished], now: Self.now, calendar: Self.calendar, limit: 3)
        #expect(agenda.day == nil)
        #expect(agenda.rows.isEmpty)
    }

    @Test func anEmptyRestOfTodayShowsTheNextDayWithEvents() {
        let dayAfter = Self.calendar.date(byAdding: .day, value: 2, to: Self.now)!
        let first = Self.event(
            title: "Grades due", start: dayAfter, duration: 1800, declined: false, allDay: false)
        let second = Self.event(
            title: "Review", start: dayAfter.addingTimeInterval(3600), duration: 1800,
            declined: false, allDay: false)
        let week = Self.event(
            title: "Later", start: dayAfter.addingTimeInterval(5 * 86_400), duration: 1800,
            declined: false, allDay: false)
        let agenda = ScheduleAgenda.upcoming(
            from: [week, second, first, Self.finished], now: Self.now, calendar: Self.calendar,
            limit: 3)
        #expect(agenda.day == Self.calendar.startOfDay(for: dayAfter))
        #expect(agenda.rows.map(\.title) == ["Grades due", "Review"])
    }

    @Test func aWideCardAddsTheNextDayWithEvents() {
        let tomorrow = Self.calendar.date(byAdding: .day, value: 1, to: Self.now)!
        let next = Self.event(
            title: "Lunch", start: tomorrow, duration: 1800, declined: false, allDay: false)
        let days = ScheduleAgenda.days(
            from: [Self.later, next], now: Self.now, calendar: Self.calendar, limit: 2,
            count: ScheduleAgenda.dayCount(span: 6))
        #expect(days.map(\.day) == [
            Self.calendar.startOfDay(for: Self.now), Self.calendar.startOfDay(for: tomorrow),
        ])
        #expect(days.map { $0.rows.map(\.title) } == [["Design review"], ["Lunch"]])
        #expect(ScheduleAgenda.dayCount(span: 3) == 1)
    }

    @Test func aLaterDayIsNeverInProgress() {
        let midnight = Self.calendar.date(
            byAdding: .day, value: 1, to: Self.calendar.startOfDay(for: Self.now))!
        let deploy = Self.event(
            title: "Midnight deploy", start: midnight, duration: 3600, declined: false,
            allDay: false)
        let onCall = Self.event(
            title: "On-call", start: Self.now.addingTimeInterval(3600), duration: 86_400,
            declined: false, allDay: false)
        let days = ScheduleAgenda.days(
            from: [deploy, onCall], now: Self.now, calendar: Self.calendar, limit: 2, count: 2)
        #expect(days.count == 2)
        #expect(days.flatMap(\.rows).allSatisfy { !$0.isInProgress })
    }

    @Test func aSecondDayNeedsEventsOfItsOwn() {
        let days = ScheduleAgenda.days(
            from: [Self.later], now: Self.now, calendar: Self.calendar, limit: 2, count: 2)
        #expect(days.count == 1)
    }

    @Test func aDayPagesTwoRowsAtATime() {
        let rows = ScheduleAgenda.upcoming(
            from: [Self.ongoing, Self.later, Self.allDay], now: Self.now, calendar: Self.calendar,
            limit: .max
        ).rows
        let pages = ScheduleAgenda.pages(of: rows)
        #expect(pages.map { $0.map(\.title) } == [["Holiday", "Stand-up"], ["Design review"]])
        #expect(ScheduleAgenda.pages(of: []).isEmpty)
    }

    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()
    /// 2027-01-15 08:00 UTC, so an hour either side stays the same day.
    private static let now = Date(timeIntervalSince1970: 1_800_000_000)

    private static let ongoing = event(
        title: "Stand-up", start: now.addingTimeInterval(-900), duration: 1800,
        declined: false, allDay: false)
    private static let later = event(
        title: "Design review", start: now.addingTimeInterval(3600), duration: 1800,
        declined: false, allDay: false)
    private static let earlier = event(
        title: "Breakfast", start: now.addingTimeInterval(-7200), duration: 600,
        declined: false, allDay: false)
    private static let declined = event(
        title: "Optional", start: now.addingTimeInterval(600), duration: 600,
        declined: true, allDay: false)
    private static let allDay = event(
        title: "Holiday", start: calendar.startOfDay(for: now), duration: 86_400, declined: false,
        allDay: true)
    private static let finished = event(
        title: "Kickoff", start: now.addingTimeInterval(-7200), duration: 1800,
        declined: false, allDay: false)

    private static func event(
        title: String, start: Date, duration: TimeInterval, declined: Bool, allDay: Bool
    ) -> MeetingEvent {
        MeetingEvent(
            id: title, title: title, start: start, end: start.addingTimeInterval(duration),
            isAllDay: allDay, isDeclined: declined, calendarID: "work", calendarName: "Work",
            calendarColor: nil, calendarItemID: title, link: nil)
    }
}
