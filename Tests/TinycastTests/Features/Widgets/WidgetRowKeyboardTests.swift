import Foundation
import Testing

@testable import Tinycast

@MainActor
@Suite
struct WidgetRowKeyboardTests {
    private let cards = [
        WidgetPlacement(source: .builtIn(.schedule)), WidgetPlacement(source: .builtIn(.note)),
        WidgetPlacement(source: .builtIn(.cpu)),
    ]

    @Test func arrowsStopAtTheEnds() {
        #expect(WidgetRowKeyboard.index(after: cards[0].id, in: cards, by: -1) == 0)
        #expect(WidgetRowKeyboard.index(after: cards[0].id, in: cards, by: 1) == 1)
        #expect(WidgetRowKeyboard.index(after: cards[2].id, in: cards, by: 1) == 2)
        #expect(WidgetRowKeyboard.index(after: UUID(), in: cards, by: 1) == nil)
    }

    @Test func noSelectionIsTheFirstCardAndARemovedOneHandsOverToItsPlace() {
        #expect(WidgetRowKeyboard.selected(in: cards, card: nil, index: 2)?.id == cards[0].id)
        #expect(WidgetRowKeyboard.selected(in: cards, card: cards[1].id, index: 0)?.id == cards[1].id)
        // The selected card left the row: the one now at its place takes over, clamped to the end.
        #expect(WidgetRowKeyboard.selected(in: cards, card: UUID(), index: 1)?.id == cards[1].id)
        #expect(WidgetRowKeyboard.selected(in: cards, card: UUID(), index: 7)?.id == cards[2].id)
        #expect(WidgetRowKeyboard.selected(in: [], card: cards[0].id, index: 0) == nil)
    }

    @Test func theSelectedCardFollowsAReorderAndHandsOverWhenRemoved() {
        let (a, b, c, d) = (UUID(), UUID(), UUID(), UUID())
        // Nothing chosen yet means the first card, which keeps the selection as it moves right.
        #expect(WidgetRowKeyboard.card(after: [a, b, c], in: [b, a, c], selected: nil) == (a, 1))
        #expect(WidgetRowKeyboard.card(after: [a, b, c, d], in: [a, c, d, b], selected: b) == (b, 3))
        // Removed: the card now at its old place takes over, clamped to the end.
        #expect(WidgetRowKeyboard.card(after: [a, b, c, d], in: [a, c, d], selected: b) == (c, 1))
        #expect(WidgetRowKeyboard.card(after: [a, c, d, b], in: [a, c, d], selected: b) == (d, 2))
        #expect(WidgetRowKeyboard.card(after: [a], in: [], selected: a) == (nil, 0))
    }

    @Test func selectionStaysOnItsRowAsTheWidgetRowAndMeetingCardComeAndGo() {
        let none = WidgetRowNavigation(hasRow: false, meetingID: nil)
        let row = WidgetRowNavigation(hasRow: true, meetingID: nil)
        let meeting = WidgetRowNavigation(hasRow: true, meetingID: "today")
        // The row arriving pushes an entry down one; leaving takes the row's own index to the top.
        #expect(row.selection(after: none, at: 2, count: 9) == 3)
        #expect(none.selection(after: row, at: 0, count: 9) == 0)
        #expect(none.selection(after: row, at: 3, count: 9) == 2)
        // A meeting card arriving under the row keeps the selected entry, and the row's.
        #expect(meeting.selection(after: row, at: 1, count: 9) == 2)
        #expect(meeting.selection(after: row, at: 0, count: 9) == 0)
        // The meeting card itself selected, and then gone: its place falls to the first result, or to
        // the row when nothing is left below it.
        #expect(row.selection(after: meeting, at: 1, count: 9) == 1)
        #expect(row.selection(after: meeting, at: 1, count: 1) == 0)
        // Right after a summon the launcher lands as upstream's does.
        let summoned = WidgetRowNavigation(hasRow: false, meetingID: nil, isPoppedToRoot: true)
        #expect(row.selection(after: summoned, at: 0, count: 9) == 1)
    }

    @Test func pagesHoldWhatUpstreamsCardsHoldAtASpan() {
        #expect(UpstreamWidgetCards.capacity(.worldClocks, span: 3, count: 9) == 3)
        #expect(UpstreamWidgetCards.capacity(.worldClocks, span: 6, count: 9) == 6)
        #expect(UpstreamWidgetCards.capacity(.chatSessions, span: 12, count: 9) == 8)
        #expect(UpstreamWidgetCards.capacity(.aiUsage, span: 6, count: 3) == 3)
        #expect(UpstreamWidgetCards.capacity(.aiUsage, span: 6, count: 5) == 4)
        #expect(UpstreamWidgetCards.capacity(.cpu, span: 12, count: 9) == 1)
    }
}
