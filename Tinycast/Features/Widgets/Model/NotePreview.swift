import Foundation

/// The note card's body: the open note with its Markdown markers stripped down to plain lines.
struct NotePreview: Sendable {
    struct Line: Identifiable, Sendable {
        let index: Int
        let text: String

        var id: Int { index }
    }

    let lines: [Line]

    /// A card is a search row's height, which leaves room under the title for one line.
    static let limit = 1

    /// The title is drawn beside the body, so a body that opens with it does not repeat it.
    static func make(source: String, title: String, limit: Int) -> Self {
        guard limit > 0 else { return Self(lines: []) }
        var stripped: [String] = []
        for line in source.split(separator: "\n", omittingEmptySubsequences: false) {
            guard let text = plain(String(line)) else { continue }
            if stripped.isEmpty, text.compare(title, options: .caseInsensitive) == .orderedSame {
                continue
            }
            stripped.append(text)
            if stripped.count == limit { break }
        }
        return Self(
            lines: stripped.enumerated().map { Line(index: $0.offset, text: $0.element) })
    }

    private static func plain(_ line: String) -> String? {
        var text = line.trimmingCharacters(in: .whitespaces)
        while text.hasPrefix("#") { text.removeFirst() }
        if text.hasPrefix("- ") || text.hasPrefix("* ") || text.hasPrefix("+ ") {
            text.removeFirst(2)
        }
        if text.hasPrefix("[ ] ") || text.hasPrefix("[x] ") || text.hasPrefix("[X] ") {
            text.removeFirst(4)
        }
        text = text.trimmingCharacters(in: .whitespaces)
        return text.isEmpty ? nil : text
    }
}
