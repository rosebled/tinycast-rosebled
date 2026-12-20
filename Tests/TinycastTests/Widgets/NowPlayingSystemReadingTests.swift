import Foundation
import Testing

@testable import Tinycast

@Suite struct NowPlayingSystemReadingTests {
    private static let now = Date(timeIntervalSince1970: 1_000)

    @Test func aPlayingTrackAdvancesFromItsTimestamp() throws {
        let output = Data(
            """
            {"title":"Song","artist":"Band","duration":200,"elapsed":10,"rate":1,
            "timestamp":990,"playing":true,"bundleIdentifier":"com.spotify.client",
            "artwork":"AAEC"}
            """.utf8)
        guard case .track(let track) = NowPlayingSystemReading.parse(output, now: Self.now) else {
            Issue.record("expected a track")
            return
        }
        #expect(track.source == .system)
        #expect(track.title == "Song")
        #expect(track.artist == "Band")
        #expect(track.position == 20)
        #expect(track.isPlaying)
        #expect(track.artworkData == Data([0, 1, 2]))
        #expect(track.appBundleIdentifier == "com.spotify.client")
    }

    @Test func nullMeansNothingIsPlaying() {
        #expect(NowPlayingSystemReading.parse(Data("null\n".utf8), now: Self.now) == .nothing)
    }

    @Test(arguments: ["", "{}", "{\"title\":\"\"}", "not json"])
    func outputWithoutATitleIsUnreadable(text: String) {
        #expect(NowPlayingSystemReading.parse(Data(text.utf8), now: Self.now) == .unreadable)
    }

    @Test func aTrackPlayingLongPastItsEndHasStalled() {
        let output = Data(
            """
            {"title":"Song","duration":192,"elapsed":189,"rate":1,"timestamp":0,"playing":true}
            """.utf8)
        guard case .track(let track) = NowPlayingSystemReading.parse(output, now: Self.now) else {
            Issue.record("expected a track")
            return
        }
        #expect(!track.isPlaying)
        #expect(track.position == 192)
    }

    @Test func aPausedTrackKeepsItsElapsedTime() {
        let output = Data(
            """
            {"title":"Song","duration":200,"elapsed":42,"rate":0,"timestamp":0,"playing":false}
            """.utf8)
        guard case .track(let track) = NowPlayingSystemReading.parse(output, now: Self.now) else {
            Issue.record("expected a track")
            return
        }
        #expect(!track.isPlaying)
        #expect(track.position == 42)
    }
}
