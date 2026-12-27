import Foundation
import Testing

@testable import Tinycast

/// The palette hides its search field for a Form, in Raycast mode as in native editors;
/// the manager's state is what decides it, on every render and on leaving.
struct RaycastFormStateTests {
    private func tree(rootedAt type: String) -> RenderTree {
        RenderTree(
            screens: [
                RenderNode(
                    id: 1, type: "__screen", props: ["active": .bool(true)],
                    children: [RenderNode(id: 2, type: type)])
            ])
    }

    @Test func aRenderedFormIsAFormAndNothingElseIs() {
        #expect(ExtensionSessionState.rendered(tree(rootedAt: "Form")).isForm)
        #expect(!ExtensionSessionState.rendered(tree(rootedAt: "List")).isForm)
        #expect(!ExtensionSessionState.rendered(tree(rootedAt: "Detail")).isForm)
        #expect(!ExtensionSessionState.idle.isForm)
        #expect(!ExtensionSessionState.launching.isForm)
        #expect(!ExtensionSessionState.needsPreferences("").isForm)
        #expect(!ExtensionSessionState.finished.isForm)
    }

    @MainActor @Test func thePaletteShowsAFormOnlyInRaycastMode() {
        let palette = PaletteState()
        palette.mode = .raycastExtensionCommand
        palette.showsExtensionForm = ExtensionSessionState.rendered(tree(rootedAt: "Form")).isForm
        #expect(palette.showsForm)

        palette.showsExtensionForm = ExtensionSessionState.idle.isForm
        #expect(!palette.showsForm)

        palette.mode = .launcher
        palette.showsExtensionForm = true
        #expect(!palette.showsForm)
    }

    @MainActor @Test func syncLeavesTheNativeFormsFlagAlone() {
        let palette = PaletteState()
        // The native Form just set the flag; a late Raycast stop syncing `false` must not clear it.
        palette.mode = .extensionCommand
        palette.showsExtensionForm = true
        RaycastExtensionCoordinator.syncFormFlag(on: palette, isForm: false)
        #expect(palette.showsExtensionForm)

        // In Raycast mode the sync owns the flag, in both directions.
        palette.mode = .raycastExtensionCommand
        RaycastExtensionCoordinator.syncFormFlag(on: palette, isForm: false)
        #expect(!palette.showsExtensionForm)
        RaycastExtensionCoordinator.syncFormFlag(on: palette, isForm: true)
        #expect(palette.showsExtensionForm)

        // Leaving to a non-extension mode still syncs, so a stale `true` never survives.
        palette.mode = .launcher
        RaycastExtensionCoordinator.syncFormFlag(on: palette, isForm: false)
        #expect(!palette.showsExtensionForm)
    }
}
