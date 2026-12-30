import Foundation
import Testing

@testable import Tinycast

/// In Release the Extensions pane is the Raycast one, so its search rows must cover
/// every row ba1faade's catalog offered for that pane.
struct RaycastSettingsSearchTests {
    /// The rows ba1faade's `SettingsSearchCatalog.extensions` listed, by anchor and title.
    private let ba1faadeRows: [(SettingsAnchor, String)] = [
        (.extensionsExtensions, "Enable extensions"),
        (.extensionsInstall, "Search extensions"),
        (.extensionsInstall, "Install from GitHub"),
        (.extensionsInstall, "Import from Raycast"),
        (.extensionsInstall, "Add from folder"),
        (.extensionsInstalled, "Installed extensions"),
        (.extensionsCompatibility, "Compatibility"),
        (.extensionsStorage, "Leftover files")
    ]

    @Test func theReleaseExtensionsRowsCoverBa1faade() {
        // Release composition: the native pane contributes no rows (#else branch is empty).
        let releaseRows = RaycastExtensionsSettingsView.searchRows
        for (anchor, title) in ba1faadeRows {
            #expect(
                releaseRows.contains { $0.anchor == anchor && $0.title == title },
                "missing \(title)")
        }
    }

    @Test func theDebugCatalogHasNoDuplicateExtensionsRows() {
        let extensions = SettingsSearchCatalog.entries.filter { $0.tab == .extensions }
        #expect(Set(extensions.map(\.id)).count == extensions.count)
        for (anchor, title) in ba1faadeRows {
            #expect(
                extensions.contains { $0.anchor == anchor && $0.title == title },
                "missing \(title)")
        }
    }
}
