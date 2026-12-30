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

@Suite struct NowPlayingPendingToggleTests {
    private static let clicked = ContinuousClock.Instant.now
    private static let until = clicked + .milliseconds(2500)
    private static let playing = NowPlayingTrack(
        source: .system, title: "Song", artist: "Band", duration: 200, position: 10, isPlaying: true)

    private var pending: NowPlayingPendingToggle {
        NowPlayingPendingToggle(after: Self.playing, until: Self.until)
    }

    @Test func aClickWantsTheOtherState() {
        #expect(!pending.isPlaying)
        #expect(Self.playing.playing(false).position == 10)
    }

    @Test func aReadStillInTheOldStateKeepsTheClickedOne() {
        let resolved = pending.resolve(Self.playing, at: Self.clicked + .milliseconds(100))
        #expect(resolved.track?.isPlaying == false)
        #expect(resolved.isPending)
    }

    @Test func aReadThatAgreesKeepsTheHoldForADoubleClicksLaggingHalf() {
        let agreeing = Self.playing.playing(false)
        let resolved = pending.resolve(agreeing, at: Self.clicked)
        #expect(resolved.track == agreeing)
        #expect(resolved.isPending)
        let lagging = pending.resolve(Self.playing, at: Self.clicked + .milliseconds(400))
        #expect(lagging.track?.isPlaying == false)
    }

    @Test func theHoldRunsOut() {
        let resolved = pending.resolve(Self.playing, at: Self.until)
        #expect(resolved.track?.isPlaying == true)
        #expect(!resolved.isPending)
    }

    @Test func anotherTrackOrNothingEndsTheHold() {
        let other = NowPlayingTrack(
            source: .system, title: "Next", artist: "Band", duration: 180, position: 0, isPlaying: true)
        let resolved = pending.resolve(other, at: Self.clicked)
        #expect(resolved.track == other)
        #expect(!resolved.isPending)
        #expect(pending.resolve(nil, at: Self.clicked).isPending == false)
        let sameTitle = NowPlayingTrack(
            source: .system, title: "Song", artist: "Cover Band", duration: 200, position: 0,
            isPlaying: true)
        let resolvedSameTitle = pending.resolve(sameTitle, at: Self.clicked)
        #expect(resolvedSameTitle.track == sameTitle)
        #expect(!resolvedSameTitle.isPending)
    }

    @Test func theSameSongInAnotherAppEndsTheHold() {
        let music = NowPlayingTrack(
            source: .system, title: "Song", artist: "Band", duration: 200, position: 0,
            isPlaying: true, appBundleIdentifier: "com.apple.Music")
        let resolved = pending.resolve(music, at: Self.clicked)
        #expect(resolved.track == music)
        #expect(!resolved.isPending)
    }
}
