import AppKit

/// AppCore's seam to the Raycast runtime: its manager and coordinator, and the Settings calls.
@MainActor
@Observable
final class RaycastExtensions {
    @ObservationIgnored private unowned let core: AppCore

    /// Lazy, so Settings' own process never builds the extension runtime.
    @ObservationIgnored private(set) lazy var manager =
        RaycastExtensionManager(clipboardStore: core.clipboardStore)
    @ObservationIgnored private(set) lazy var coordinator = RaycastExtensionCoordinator(
        extensions: manager, palette: core.palette, paletteCoordinator: core.paletteCoordinator,
        settingsCoordinator: core.settingsCoordinator, settings: core.settings, core: core)

    init(core: AppCore) {
        self.core = core
    }

    func start() {
        manager.start(appIndex: core.appIndex, coordinator: coordinator)
        manager.onDidUninstall = { [weak coordinator] entryIDs in
            coordinator?.removeExtensionReferences(entryIDs: entryIDs)
        }
        coordinator.applyEnabled()
    }

    func applyEnabled() {
        coordinator.applyEnabled()
    }

    func applyLauncherPresence() {
        coordinator.applyExtensionsLauncherPresence()
    }

    /// The dark icons a command shipped resolve again when the surface moves.
    func publishEntries() {
        manager.publishLauncherEntries()
    }

    /// The screen the palette draws for the running Raycast command, empty for every other mode.
    func screen(mode: PaletteMode, query: String) -> RaycastExtensionScreen {
        guard mode == .raycastExtensionCommand,
            case .rendered(let tree) = manager.state
        else { return .empty }
        return RaycastExtensionScreen(tree: tree, query: query)
    }

    /// Ends the running command's session, which Escape leaving any other way still must.
    func stopIfRunning() {
        guard manager.running != nil else { return }
        Task { await manager.stop() }
    }

    /// A command that took over the search text filters its own list as the query moves.
    func noteSearchQueryChanged(mode: PaletteMode, query: String) {
        guard mode == .raycastExtensionCommand,
            let handler = screen(mode: mode, query: query).searchTextHandler
        else { return }
        manager.dispatch(handler: handler, arguments: [query])
    }

    /// Anything typed while the command was still starting predates its handler.
    func noteSearchTextHandler(
        previous: String?, handler: String?, mode: PaletteMode, query: String
    ) {
        guard previous == nil, let handler, !query.isEmpty, mode == .raycastExtensionCommand
        else { return }
        manager.dispatch(handler: handler, arguments: [query])
    }

    var isRunning: Bool { manager.running != nil }

    /// A `raycast://` (or `tinycast://extensions`) link AppCore could not hand to a built-in
    /// coordinator: the command it names, its Store install, or the launcher for any other claim.
    @discardableResult
    func handleDeepLink(_ url: URL) -> Bool {
        guard ExtensionDeepLink.claims(url) else { return false }
        guard let route = ExtensionDeepLink.route(url: url) else {
            core.paletteCoordinator.showPalette(mode: .launcher, restoreAnyMode: true)
            return true
        }
        switch route {
        case .command(let link): coordinator.runDeepLink(link)
        case .storeInstall(let install): coordinator.showStoreInstall(install)
        }
        return true
    }

    func showBackupNotice() {
        Task {
            await RaycastBackupNotice.show(
                enabled: core.settings.raycastExtensionsEnabled, defaults: .standard,
                present: { await core.presentDialog($0) }
            ) { [core] in
                if ProcessRole.current == .main, core.paletteCoordinator.isVisible {
                    core.paletteCoordinator.hidePalette(restoreFocus: false)
                }
                core.settingsCoordinator.showSettings(
                    tab: .extensions, revealing: RaycastBackupNotice.Guide.target)
            }
        }
    }

    // MARK: - Settings' calls

    func setAppearance(_ appearance: ExtensionAppearance?, for name: String) {
        manager.setAppearance(appearance, for: name)
    }

    func setBackgroundEnabled(_ enabled: Bool, extension name: String, command: String) {
        manager.setBackgroundEnabled(enabled, extension: name, command: command)
    }

    func setPreference(extension name: String, key: String, value: ExtensionPreferenceValue?) {
        manager.storage.setPreference(extension: name, key: key, value: value)
    }

    func perform(
        _ call: RaycastExtensionCall,
        report: @escaping @MainActor @Sendable (ExtensionCallEvent) -> Void
    ) async throws -> ExtensionCallResult {
        let manager = manager
        let onProgress: @Sendable (ExtensionInstaller.Progress) -> Void = { progress in
            Task { @MainActor in report(.installing(progress)) }
        }
        var result = ExtensionCallResult()
        switch call {
        case .refresh:
            await manager.refresh()
        case .checkForUpdates:
            await manager.checkForUpdates()
        case .installFolder(let folder):
            try await manager.install(from: folder)
        case .importFromRaycast(let directories):
            let chosen = await Task.detached(priority: .userInitiated) {
                ExtensionCatalog.importableFromRaycast().filter { directories.contains($0.directory) }
            }.value
            try Task.checkCancellation()
            result.failures = await manager.importAllFromRaycast(chosen) { report(.imported($0)) }
        case .update(let names):
            result.failures = await manager.update(names)
        case .installListing(let listing):
            try await manager.install(listing, onProgress: onProgress)
        case .installGitHub(let source):
            let settings = core.settings
            result.installedTitle = try await manager.install(
                source, packageManager: settings.extensionPackageManager,
                additionalSearchPaths: settings.extensionCustomSearchPaths,
                onProgress: onProgress
            ).title
        case .uninstall(let name):
            if let owner = manager.installed.first(where: { $0.manifest.name == name }) {
                await manager.uninstall(owner)
            }
        }
        return result
    }

    func status() -> MainAppStatus.RaycastExtensions {
        let manager = manager
        var status = MainAppStatus.RaycastExtensions(
            catalogRevision: manager.installed.hashValue,
            updates: manager.updates.mapValues(\.title), updating: manager.updating)
        status.widgetPlacements = core.widgetRow.placements
        status.widgetsHidden = core.widgetRow.isHidden
        for owner in manager.installed {
            let name = owner.manifest.name
            status.appearances[name] = manager.appearances.appearance(for: name)
            for command in owner.manifest.commands {
                var metadata = manager.backgroundInfo(extension: name, command: command.name)
                metadata.menuBarSnapshot = nil
                let reference = ExtensionCommandRef(extensionName: name, commandName: command.name)
                status.commands[reference.entryID] = metadata
            }
        }
        return status
    }
}
