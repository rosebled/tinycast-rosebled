import Foundation
import Testing

@testable import Tinycast

struct RosebledDefaultsMigrationTests {
    private let scratch: ScratchDefaults
    private var defaults: UserDefaults { scratch.defaults }

    init() throws {
        scratch = try ScratchDefaults("rosebled-migration")
    }

    @Test func oldKeysMoveIntoUnsetNewOnesWithTheirType() {
        defaults.set("ghostty", forKey: "rosebludFallbackTerminal")
        defaults.set(17, forKey: "rosebludSearchTextSize")
        RosebledDefaultsMigration.run(in: defaults)
        #expect(defaults.string(forKey: "rosebledFallbackTerminal") == "ghostty")
        #expect(defaults.integer(forKey: "rosebledSearchTextSize") == 17)
        #expect(defaults.object(forKey: "rosebludFallbackTerminal") == nil)
    }

    @Test func aNewValueWinsOverAnOldOne() {
        defaults.set("iterm", forKey: "rosebludFallbackTerminal")
        defaults.set("ghostty", forKey: "rosebledFallbackTerminal")
        RosebledDefaultsMigration.run(in: defaults)
        #expect(defaults.string(forKey: "rosebledFallbackTerminal") == "ghostty")
        #expect(defaults.object(forKey: "rosebludFallbackTerminal") == nil)
    }

    @Test func aLoneOldKeyMovesAndAnUnwrittenOneStaysAbsent() {
        defaults.set("beta", forKey: "rosebludUpdateChannel")
        defaults.set(true, forKey: "rosebledDictationLiveTranscript")
        RosebledDefaultsMigration.run(in: defaults)
        #expect(defaults.string(forKey: "rosebledUpdateChannel") == "beta")
        #expect(defaults.object(forKey: "rosebludDictationLiveTranscript") == nil)
    }

    @Test func onlyTheListedKeysMove() {
        defaults.set("x", forKey: "unrelatedKey")
        defaults.set("y", forKey: "rosebludLookalike")
        RosebledDefaultsMigration.run(in: defaults)
        #expect(defaults.string(forKey: "unrelatedKey") == "x")
        #expect(defaults.string(forKey: "rosebludLookalike") == "y")
    }

    @Test func aSecondRunChangesNothing() {
        defaults.set("emoji", forKey: "rosebludSearchBarIcon")
        RosebledDefaultsMigration.run(in: defaults)
        RosebledDefaultsMigration.run(in: defaults)
        #expect(defaults.string(forKey: "rosebledSearchBarIcon") == "emoji")
    }
}
