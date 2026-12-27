import Foundation

/// Raycast's card widths: shares of one twelve-column row that always fill it.
enum WidgetRowLayout {
    static let columns = 12
    static let maximumWidgets = 4

    /// Every arrangement a row of `count` cards may take, in sheet order.
    static func arrangements(for count: Int) -> [[Int]] {
        switch count {
        case 1: return [[12]]
        case 2: return [[3, 9], [4, 8], [6, 6], [8, 4], [9, 3]]
        case 3: return [[4, 4, 4], [6, 3, 3], [3, 6, 3], [3, 3, 6]]
        case 4: return [[3, 3, 3, 3]]
        default: return []
        }
    }

    static func equalSplit(for count: Int) -> [Int] {
        guard count > 0, count <= maximumWidgets else { return [] }
        return Array(repeating: columns / count, count: count)
    }

    /// A stored row that no longer fills the sheet falls back to an equal split.
    static func normalised(_ spans: [Int]) -> [Int] {
        guard !spans.isEmpty else { return [] }
        guard arrangements(for: spans.count).contains(spans) else {
            return equalSplit(for: spans.count)
        }
        return spans
    }

    /// The next arrangement where card `index` grows, or nil at its widest.
    static func larger(_ spans: [Int], index: Int) -> [Int]? {
        step(spans, index: index, wider: true)
    }

    /// The next arrangement where card `index` shrinks, or nil at its narrowest.
    static func smaller(_ spans: [Int], index: Int) -> [Int]? {
        step(spans, index: index, wider: false)
    }

    /// Every width card `index` may take in a row of this size, narrowest first.
    static func widths(_ spans: [Int], index: Int) -> [Int] {
        let current = normalised(spans)
        guard current.indices.contains(index) else { return [] }
        return Array(Set(arrangements(for: current.count).map { $0[index] })).sorted()
    }

    /// The arrangement giving card `index` exactly `span` columns, the others moving least; nil if none does.
    static func resized(_ spans: [Int], index: Int, to span: Int) -> [Int]? {
        let current = normalised(spans)
        guard current.indices.contains(index) else { return nil }
        let candidates = arrangements(for: current.count).filter { $0[index] == span }
        return candidates.min { distance($0, current) < distance($1, current) }
    }

    private static func distance(_ lhs: [Int], _ rhs: [Int]) -> Int {
        zip(lhs, rhs).reduce(0) { $0 + abs($1.0 - $1.1) }
    }

    /// Nearest first: a card grows one step at a time across the sheet.
    private static func step(_ spans: [Int], index: Int, wider: Bool) -> [Int]? {
        let current = normalised(spans)
        guard current.indices.contains(index) else { return nil }
        let span = current[index]
        let candidates = arrangements(for: current.count).filter {
            wider ? $0[index] > span : $0[index] < span
        }
        return candidates.min { abs($0[index] - span) < abs($1[index] - span) }
    }
}
