import AppKit

/// A card has no surface, so anything needing one stays inert unless a click asked for it.
@MainActor
final class ExtensionWidgetHost: ExtensionHostContext {
    let owner: InstalledExtension
    let storage: ExtensionStorage
    private var isInteractive: Bool
    private weak var manager: RaycastExtensionManager?
    private weak var coordinator: RaycastExtensionCoordinator?

    init(
        owner: InstalledExtension, launchType: ExtensionLaunchType, storage: ExtensionStorage,
        manager: RaycastExtensionManager, coordinator: RaycastExtensionCoordinator
    ) {
        self.owner = owner
        isInteractive = launchType == .userInitiated
        self.storage = storage
        self.manager = manager
        self.coordinator = coordinator
    }

    var activeExtensionName: String? { owner.manifest.name }
    var activeLaunchType: ExtensionLaunchType { isInteractive ? .userInitiated : .background }
    var targetApp: NSRunningApplication? { NSWorkspace.shared.frontmostApplication }
    var applicationURLs: [URL] { coordinator?.applicationURLs ?? [] }

    func enableInteraction() { isInteractive = true }
    /// A background run never pastes; a click pastes where the palette was opened over.
    func dismissForPaste() -> InjectionTarget? { isInteractive ? coordinator?.dismissForPaste() : nil }
    func closeMainWindow(clearRootSearch: Bool) {}
    func reopenPalette() { coordinator?.reopenPalette(hasRunningCommand: false) }
    func popToRoot() {}
    func clearSearchBar() {}
    func openPreferences(scope: String) { coordinator?.showExtensionSettings(for: owner) }
    /// A widget has no command row to subtitle.
    func updateCommandMetadata(subtitle: String?) {}
    func present(toast: ExtensionToast) -> Int { 0 }
    func update(toast id: Int, with toast: ExtensionToast) {}
    func hide(toast id: Int) {}

    func showHUD(_ text: String) {
        guard isInteractive else { return }
        coordinator?.showHUD(text)
    }

    func confirmAlert(_ alert: ExtensionAlert) async -> Bool {
        guard isInteractive else { return false }
        return await coordinator?.confirmExtensionAlert(alert) ?? false
    }

    func openWithPicker(path: String) async { await manager?.openWithPicker(path: path) }

    func launch(
        command: String, extensionName: String?, arguments: [String: String],
        fallbackText: String?, launchType: ExtensionLaunchType, launchContext: [String: RenderValue]
    ) throws {
        try manager?.launch(
            command: command, extensionName: extensionName ?? owner.manifest.name,
            arguments: arguments, fallbackText: fallbackText, launchType: launchType,
            launchContext: launchContext)
    }

    func launch(_ link: ExtensionDeepLink) throws { try manager?.launch(link) }
}
