import Foundation
import Testing

@testable import Tinycast

/// Both extension hosts publish into the launcher; the list must draw every kind it is handed.
@MainActor
struct RaycastLauncherKindTests {
    private let home = URL(filePath: "/Users/tester", directoryHint: .isDirectory)

    private func entry(_ id: String, kind: AppEntry.Kind) -> AppEntry {
        AppEntry(id: id, name: id, url: home.appending(path: id), bundleID: nil, kind: kind)
    }

    private func list(_ results: [AppEntry]) -> LauncherList {
        LauncherList(
            results: results, selectedRowID: nil, favorites: [], meetingCount: 0,
            suggestionCount: 0, matchCount: 0, numbersResults: false,
            scroll: ScrollIntent(kind: .top), widgetsOnly: false, widgetSlots: [],
            selectedWidget: nil, onWidgetActions: { _ in }, card: nil,
            onActivate: { _ in }, onActions: { _ in }, onActivateFavorite: { _ in },
            onFavoriteActions: { _ in }, onDropped: {})
    }

    @Test func rowsMatchTheFlatIndexWithBothExtensionKinds() {
        // Publication order: applications, then Raycast commands, then native commands.
        let results = [
            entry("app", kind: .application),
            entry("extension:hello/greet", kind: .raycastExtensionCommand),
            entry("extension-command:Hello/greet", kind: .extensionCommand),
            entry("link", kind: .quicklink)
        ]
        let rows = list(results).rows
        let drawn = rows.compactMap { row -> String? in
            if case .app(let entry) = row { return entry.id }
            return nil
        }
        #expect(drawn == results.map(\.id))

        let headers = rows.compactMap { row -> String? in
            if case .header(let title) = row { return title }
            return nil
        }
        #expect(headers.filter { $0 == "Extensions" }.count == 1)
    }

    @Test func anExtensionCategoryWordMatchesBothKinds() {
        let matching = AppEntry.Kind.matching(by: LauncherOrder.CategoryQuery("extensions"))
        #expect(matching.contains(.raycastExtensionCommand))
        #expect(matching.contains(.extensionCommand))
    }
}
