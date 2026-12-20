import Foundation
import Testing

@testable import Tinycast

struct NotePreviewTests {
    @Test func markersAreStrippedDownToTheWords() {
        let preview = NotePreview.make(
            source: """
                # Groceries
                - Milk
                * Eggs
                + Bread
                [ ] Call mum
                [x] Water plants
                """, title: "Groceries", limit: 10)
        #expect(preview.lines.map(\.text) == ["Milk", "Eggs", "Bread", "Call mum", "Water plants"])
    }

    @Test func theTitleIsNotRepeatedAsTheFirstLine() {
        let preview = NotePreview.make(source: "Groceries\nMilk", title: "Groceries", limit: 4)
        #expect(preview.lines.map(\.text) == ["Milk"])
    }

    @Test func blankLinesAreSkippedRatherThanCounted() {
        let preview = NotePreview.make(source: "\n\nOne\n\n\nTwo\n", title: "Note", limit: 2)
        #expect(preview.lines.map(\.text) == ["One", "Two"])
    }

    @Test func aWiderCardShowsMoreLines() {
        let preview = NotePreview.make(source: "One\nTwo\nThree\nFour\nFive", title: "Note", limit: 3)
        #expect(preview.lines.count == 3)
        #expect(NotePreview.make(source: "One", title: "Note", limit: 0).lines.isEmpty)
    }
}
