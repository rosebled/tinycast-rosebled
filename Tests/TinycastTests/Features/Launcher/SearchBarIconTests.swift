import Foundation
import Testing

@testable import Tinycast

struct SearchBarIconTests {
    @Test(arguments: [
        ("🚀", "🚀"), ("😀🚀", "🚀"), ("🚀a", "🚀"), ("❤️", "❤️"), ("👍🏽", "👍🏽"), ("👩‍💻", "👩‍💻"),
        ("🇫🇷", "🇫🇷"), ("1️⃣", "1️⃣")
    ])
    func theLastEmojiTypedIsKept(_ typed: String, _ expected: String) {
        #expect(SearchBarIcon.emoji(in: typed) == expected)
    }

    @Test(arguments: ["abc", "", "1", "©"])
    func textWithoutAnEmojiHasNone(_ typed: String) {
        #expect(SearchBarIcon.emoji(in: typed) == nil)
    }

    @Test func theDefaultIsOneEmoji() {
        #expect(SearchBarIcon.emoji(in: SearchBarIcon.defaultEmoji) == SearchBarIcon.defaultEmoji)
    }
}
