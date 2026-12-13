import Foundation
import Testing

@testable import Tinycast

struct ExtensionWidgetLayoutTests {
    @Test(arguments: [1, 2, 3, 4])
    func everyArrangementFillsTheRow(count: Int) {
        let arrangements = ExtensionWidgetLayout.arrangements(for: count)
        #expect(!arrangements.isEmpty)
        for arrangement in arrangements {
            #expect(arrangement.count == count)
            #expect(arrangement.reduce(0, +) == ExtensionWidgetLayout.columns)
        }
        #expect(Set(arrangements).count == arrangements.count)
    }

    @Test func theSheetIsRayscastsOwn() {
        #expect(ExtensionWidgetLayout.arrangements(for: 1) == [[12]])
        #expect(ExtensionWidgetLayout.arrangements(for: 2).count == 5)
        #expect(ExtensionWidgetLayout.arrangements(for: 3) == [[4, 4, 4], [6, 3, 3], [3, 6, 3], [3, 3, 6]])
        #expect(ExtensionWidgetLayout.arrangements(for: 4) == [[3, 3, 3, 3]])
    }

    @Test func aFifthCardHasNoArrangement() {
        #expect(ExtensionWidgetLayout.arrangements(for: 5).isEmpty)
        #expect(ExtensionWidgetLayout.maximumWidgets == 4)
    }

    @Test(arguments: [
        ([12], [12]),
        ([3, 9], [3, 9]),
        ([9, 3], [9, 3]),
        ([4, 4, 4], [4, 4, 4]),
        ([6, 3, 3], [6, 3, 3])
    ])
    func aRowThatFillsTheSheetIsKept(_ spans: [Int], _ expected: [Int]) {
        #expect(ExtensionWidgetLayout.normalised(spans) == expected)
    }

    @Test(arguments: [
        ([5, 7], [6, 6]),
        ([12, 12], [6, 6]),
        ([3, 3, 12], [4, 4, 4]),
        ([2, 2, 2, 2], [3, 3, 3, 3])
    ])
    func aStoredRowThatNoLongerFitsTakesAnEqualSplit(_ spans: [Int], _ expected: [Int]) {
        #expect(ExtensionWidgetLayout.normalised(spans) == expected)
    }

    @Test func twoCardsGrowAndShrinkOneStepAtATime() {
        #expect(ExtensionWidgetLayout.larger([6, 6], index: 0) == [8, 4])
        #expect(ExtensionWidgetLayout.larger([8, 4], index: 0) == [9, 3])
        #expect(ExtensionWidgetLayout.larger([9, 3], index: 0) == nil)
        #expect(ExtensionWidgetLayout.smaller([3, 9], index: 0) == nil)
        #expect(ExtensionWidgetLayout.smaller([6, 6], index: 1) == [8, 4])
    }

    @Test func threeCardsMoveTheirShareBetweenThem() {
        #expect(ExtensionWidgetLayout.larger([4, 4, 4], index: 1) == [3, 6, 3])
        #expect(ExtensionWidgetLayout.smaller([4, 4, 4], index: 1) == [6, 3, 3])
        #expect(ExtensionWidgetLayout.larger([6, 3, 3], index: 1) == [4, 4, 4])
    }

    @Test func fourCardsAreAllTheSameSize() {
        #expect(ExtensionWidgetLayout.larger([3, 3, 3, 3], index: 0) == nil)
        #expect(ExtensionWidgetLayout.smaller([3, 3, 3, 3], index: 3) == nil)
    }

    @Test func anIndexOutsideTheRowHasNowhereToGrow() {
        #expect(ExtensionWidgetLayout.larger([6, 6], index: 2) == nil)
        #expect(ExtensionWidgetLayout.smaller([], index: 0) == nil)
    }
}
