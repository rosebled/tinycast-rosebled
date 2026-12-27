import Foundation
import Testing

@testable import Tinycast

/// The `raycast://` links 0.22.0 answered: extension commands by slug, Store installs, theme and
/// confetti links, and the schemes that carry them.
struct RaycastDeepLinkTests {
    @Test func aCommandLinkParsesBySlug() throws {
        let link = try #require(Self.command("raycast://extensions/demo/search"))
        #expect(link.extensionName == "demo")
        #expect(link.commandName == "search")
        #expect(link.ownerOrAuthor == nil)
    }

    @Test func anOwnerScopedLinkParsesItsOwner() throws {
        let link = try #require(Self.command("raycast://extensions/owner/demo/search"))
        #expect(link.ownerOrAuthor == "owner")
        #expect(link.extensionCandidates == ["owner/demo", "demo"])
    }

    @Test func theTinycastAndComRaycastHostsParseTheSameWay() throws {
        #expect(Self.command("tinycast://extensions/demo/search")?.commandName == "search")
        #expect(Self.command("tinycast-dev://extensions/demo/search")?.commandName == "search")
        #expect(Self.command("com.raycast:/extensions/demo/search")?.commandName == "search")
    }

    @Test func argumentsAndFallbackTextRideAlong() throws {
        let link = try #require(
            Self.command(
                "raycast://extensions/demo/search?arguments=%7B%22query%22%3A%22hi%22%7D&fallbackText=hi"))
        #expect(link.arguments == ["query": "hi"])
        #expect(link.fallbackText == "hi")
    }

    @Test(arguments: ["launchType=background", "launch_type=BACKGROUND"])
    func aBackgroundLaunchTypeRidesAlong(_ query: String) throws {
        let link = try #require(Self.command("raycast://extensions/demo/search?\(query)"))
        #expect(link.launchType == .background)
        #expect(Self.command("raycast://extensions/demo/search")?.launchType == .userInitiated)
    }

    @Test func aThemeLinkParsesAndOnlyApplyLinksSkipTheAsk() throws {
        let colors = Array(repeating: "%23000000", count: 12).joined(separator: ",")
        let base = "raycast://theme?name=Test&author=A&appearance=dark&colors=\(colors)"
        let offered = try #require(Self.url(base).flatMap { RaycastThemeLink(url: $0) })
        #expect(!offered.applies)
        guard case .theme(let theme) = offered.target else {
            Issue.record("Expected a theme target")
            return
        }
        #expect(theme.name == "Test" && theme.appearance == .dark && theme.colors.count == 12)
        let applying = try #require(Self.url(base + "&apply=1").flatMap { RaycastThemeLink(url: $0) })
        #expect(applying.applies)
    }

    @Test func aStoreLinkIsAnInstallNotACommand() throws {
        let url = try #require(Self.url("raycast://extensions/owner/demo?source=webstore"))
        let route = try #require(ExtensionDeepLink.route(url: url))
        guard case .storeInstall(let install) = route else {
            Issue.record("Expected a Store install")
            return
        }
        #expect(install.handle == "owner")
        #expect(install.name == "demo")
    }

    @Test func aBuiltLinkReadsBackThroughTheRoute() throws {
        let url = try #require(
            ExtensionDeepLink.url(
                extensionName: "demo", commandName: "search", arguments: ["query": "a b"],
                scheme: "tinycast"))
        #expect(url.absoluteString.contains("tinycast://extensions/demo/search"))
        let link = try #require(Self.command(url.absoluteString))
        #expect(link.arguments == ["query": "a b"])
    }

    @Test(arguments: [
        "raycast://command/clipboard-history", "raycast://extensions", "raycast://extensions/only",
        "https://example.com/extensions/demo/search"
    ])
    func aNonCommandLinkIsNoRoute(_ text: String) {
        #expect(Self.command(text) == nil)
    }

    @MainActor @Test func confettiLinksAreClaimedInEverySpelling() {
        #expect(Self.url("raycast://confetti").map(ConfettiOverlay.claims) == true)
        #expect(Self.url("com.raycast://confetti").map(ConfettiOverlay.claims) == true)
        #expect(Self.url("tinycast://confetti").map(ConfettiOverlay.claims) == true)
        #expect(Self.url("raycast://extensions/demo/search").map(ConfettiOverlay.claims) != true)
    }

    private static func command(_ text: String) -> ExtensionDeepLink? {
        guard let url = url(text),
            case .command(let link)? = ExtensionDeepLink.route(url: url)
        else { return nil }
        return link
    }

    private static func url(_ text: String) -> URL? {
        URL(string: text)
    }
}
