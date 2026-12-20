import Foundation
import Testing

@testable import Tinycast

struct WidgetRowLayoutTests {
    @Test(arguments: [1, 2, 3, 4])
    func everyArrangementFillsTheRow(count: Int) {
        let arrangements = WidgetRowLayout.arrangements(for: count)
        #expect(!arrangements.isEmpty)
        for arrangement in arrangements {
            #expect(arrangement.count == count)
            #expect(arrangement.reduce(0, +) == WidgetRowLayout.columns)
        }
        #expect(Set(arrangements).count == arrangements.count)
    }

    @Test func theSheetIsRayscastsOwn() {
        #expect(WidgetRowLayout.arrangements(for: 1) == [[12]])
        #expect(WidgetRowLayout.arrangements(for: 2).count == 5)
        #expect(WidgetRowLayout.arrangements(for: 3) == [[4, 4, 4], [6, 3, 3], [3, 6, 3], [3, 3, 6]])
        #expect(WidgetRowLayout.arrangements(for: 4) == [[3, 3, 3, 3]])
    }

    @Test func aFifthCardHasNoArrangement() {
        #expect(WidgetRowLayout.arrangements(for: 5).isEmpty)
        #expect(WidgetRowLayout.maximumWidgets == 4)
    }

    @Test(arguments: [
        ([12], [12]),
        ([3, 9], [3, 9]),
        ([9, 3], [9, 3]),
        ([4, 4, 4], [4, 4, 4]),
        ([6, 3, 3], [6, 3, 3])
    ])
    func aRowThatFillsTheSheetIsKept(_ spans: [Int], _ expected: [Int]) {
        #expect(WidgetRowLayout.normalised(spans) == expected)
    }

    @Test(arguments: [
        ([5, 7], [6, 6]),
        ([12, 12], [6, 6]),
        ([3, 3, 12], [4, 4, 4]),
        ([2, 2, 2, 2], [3, 3, 3, 3])
    ])
    func aStoredRowThatNoLongerFitsTakesAnEqualSplit(_ spans: [Int], _ expected: [Int]) {
        #expect(WidgetRowLayout.normalised(spans) == expected)
    }

    @Test func twoCardsGrowAndShrinkOneStepAtATime() {
        #expect(WidgetRowLayout.larger([6, 6], index: 0) == [8, 4])
        #expect(WidgetRowLayout.larger([8, 4], index: 0) == [9, 3])
        #expect(WidgetRowLayout.larger([9, 3], index: 0) == nil)
        #expect(WidgetRowLayout.smaller([3, 9], index: 0) == nil)
        #expect(WidgetRowLayout.smaller([6, 6], index: 1) == [8, 4])
    }

    @Test func threeCardsMoveTheirShareBetweenThem() {
        #expect(WidgetRowLayout.larger([4, 4, 4], index: 1) == [3, 6, 3])
        #expect(WidgetRowLayout.smaller([4, 4, 4], index: 1) == [6, 3, 3])
        #expect(WidgetRowLayout.larger([6, 3, 3], index: 1) == [4, 4, 4])
    }

    @Test func fourCardsAreAllTheSameSize() {
        #expect(WidgetRowLayout.larger([3, 3, 3, 3], index: 0) == nil)
        #expect(WidgetRowLayout.smaller([3, 3, 3, 3], index: 3) == nil)
    }

    @Test func aCardOffersOnlyTheWidthsItsRowCanTake() {
        #expect(WidgetRowLayout.widths([6, 6], index: 0) == [3, 4, 6, 8, 9])
        #expect(WidgetRowLayout.widths([4, 4, 4], index: 0) == [3, 4, 6])
        #expect(WidgetRowLayout.widths([12], index: 0) == [12])
        #expect(WidgetRowLayout.widths([3, 3, 3, 3], index: 4).isEmpty)
    }

    @Test func pickingAWidthMovesTheOtherCardsTheLeast() {
        #expect(WidgetRowLayout.resized([6, 6], index: 1, to: 9) == [3, 9])
        #expect(WidgetRowLayout.resized([4, 4, 4], index: 2, to: 6) == [3, 3, 6])
        #expect(WidgetRowLayout.resized([6, 3, 3], index: 1, to: 4) == [4, 4, 4])
        #expect(WidgetRowLayout.resized([4, 4, 4], index: 0, to: 8) == nil)
    }

    @Test func anIndexOutsideTheRowHasNowhereToGrow() {
        #expect(WidgetRowLayout.larger([6, 6], index: 2) == nil)
        #expect(WidgetRowLayout.smaller([], index: 0) == nil)
    }
}
