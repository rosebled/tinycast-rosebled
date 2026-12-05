import Foundation
import Testing

@testable import Tinycast

/// tinycast-rosebled: About's Stable / Beta picker (`UpdateTrack`).
@MainActor
struct UpdateTrackTests {
    @Test(arguments: [(String?.none, UpdateTrack.stable), ("nightly", .stable), ("beta", .beta)])
    func aSavedTrackReadsBackAndAnythingElseIsStable(_ saved: String?, _ expected: UpdateTrack) {
        #expect(UpdateTrack(saved: saved) == expected)
    }

    @Test func betaWidensOnlyTheStableChannel() {
        #expect(ReleaseChannel.stable.following(.stable) == .stable)
        #expect(ReleaseChannel.stable.following(.beta) == .stableAndBeta)
        #expect(ReleaseChannel.beta.following(.beta) == .beta)
        #expect(ReleaseChannel.development.following(.beta) == .development)
        #expect(ReleaseChannel.stableAndBeta.accepts(prerelease: true))
        #expect(ReleaseChannel.stableAndBeta.accepts(prerelease: false))
        #expect(ReleaseChannel.stableAndBeta.updatesItself)
    }

    @Test func betaTakesABetaNewerThanTheLastRelease() {
        let body = Self.feed(("v0.3.0", false), ("v0.4.0-beta.2", true))
        let newest = ReleaseFeed.newest(from: body, channel: .stableAndBeta, architecture: .appleSilicon)
        #expect(newest?.version == AppVersion("0.4.0-beta.2"))
    }

    @Test func aReleaseSupersedesItsBetasOnBeta() throws {
        let body = Self.feed(("v0.4.0-beta.2", true), ("v0.4.0", false))
        let newest = ReleaseFeed.newest(from: body, channel: .stableAndBeta, architecture: .appleSilicon)
        #expect(newest?.version == AppVersion("0.4.0"))
        #expect(ReleaseFeed.offer(newest, running: try #require(AppVersion("0.4.0-beta.2"))) != nil)
    }

    @Test func leavingBetaNeverOffersAnOlderRelease() throws {
        let body = Self.feed(("v0.3.0", false), ("v0.4.0-beta.2", true))
        let newest = ReleaseFeed.newest(from: body, channel: .stable, architecture: .appleSilicon)
        #expect(ReleaseFeed.offer(newest, running: try #require(AppVersion("0.4.0-beta.2"))) == nil)
    }

    @Test func stableDropsACachedBetaBeforeTheNextCheck() throws {
        let scratch = try ScratchDirectory("update-track")
        let file = scratch.url.appending(path: "update-check.json")
        let beta = try #require(
            ReleaseFeed.newest(
                from: Self.feed(("v1.1.0-beta.3", true)), channel: .stableAndBeta, architecture: .current))
        let cache: [String: Any] = [
            "lastCheckedAt": Date.distantPast.timeIntervalSinceReferenceDate,
            "latest": try JSONSerialization.jsonObject(with: JSONEncoder().encode(beta))
        ]
        try JSONSerialization.data(withJSONObject: cache).write(to: file)
        let store = UpdateCheckStore(
            channel: .stable, track: .beta, runningVersion: AppVersion("1.0.0"), fileURL: file,
            fetch: { Data() })
        #expect(store.update?.version == beta.version)
        store.track = .stable
        #expect(store.update == nil)
    }

    private static func feed(_ releases: (tag: String, prerelease: Bool)...) -> Data {
        let entries = releases.map { tag, prerelease in
            let version = tag.dropFirst()
            return """
                {"tag_name":"\(tag)","prerelease":\(prerelease),"draft":false,"assets":[
                    {"name":"Tinycast-Universal-\(version).zip","size":100,
                     "browser_download_url":"https://example.com/update.zip"}]}
                """
        }
        return Data("[\(entries.joined(separator: ","))]".utf8)
    }
}
