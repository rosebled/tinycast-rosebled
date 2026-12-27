import AppKit

/// How a command meets the palette: launching, leaving, and the host callbacks it can make.
@MainActor
final class RaycastExtensionCoordinator {
    private let extensions: RaycastExtensionManager
    private let palette: PaletteState
    private let paletteCoordinator: PaletteCoordinator
    private let settingsCoordinator: SettingsCoordinator
    private let settings: AppSettings
    /// Message-HUD presentation only — never for state this type owns.
    private unowned let core: AppCore

    init(
        extensions: RaycastExtensionManager,
        palette: PaletteState,
        paletteCoordinator: PaletteCoordinator,
        settingsCoordinator: SettingsCoordinator,
        settings: AppSettings,
        core: AppCore
    ) {
        self.extensions = extensions
        self.palette = palette
        self.paletteCoordinator = paletteCoordinator
        self.settingsCoordinator = settingsCoordinator
        self.settings = settings
        self.core = core
    }

    // MARK: - Feature presence

    /// Applies both switches as they stand — on launch, and after a backup import moves them.
    func applyEnabled() {
        extensions.setShowsInLauncher(settings.extensionsShowInLauncher)
        Task { await extensions.setEnabled(settings.raycastExtensionsEnabled) }
    }

    /// Also consent to run third-party JavaScript, so it asks; the switch's track starts them.
    func setRaycastExtensionsEnabled(_ enabled: Bool) {
        guard enabled != settings.raycastExtensionsEnabled else { return }
        guard enabled else {
            settings.raycastExtensionsEnabled = false
            return
        }

        NSApp.activate(ignoringOtherApps: true)
        Task {
            guard
                await core.confirm(
                    title: String(localized: "Enable extensions?"),
                    message: String(
                        localized: """
                            Extensions are third-party JavaScript, run on this Mac. A running command \
                            holds a JavaScript engine in memory until you leave it — expect Tinycast \
                            to use noticeably more RAM while one is open.
                            """),
                    symbol: "puzzlepiece.extension", confirmTitle: String(localized: "Enable"),
                    tone: .neutral, confirmRole: .standard)
            else { return }

            settings.raycastExtensionsEnabled = true
        }
    }

    func applyExtensionsLauncherPresence() {
        extensions.setShowsInLauncher(settings.extensionsShowInLauncher)
    }

    /// Resolved from the installed set: the launcher may never have been opened.
    func runExtensionCommand(entryID: String) {
        guard settings.raycastExtensionsEnabled,
            let entry = extensions.launcherEntry(forEntryID: entryID)
        else { return }
        // The shortcut's second press closes its command, as a mode command's does.
        if paletteCoordinator.isShowing(.raycastExtensionCommand),
            extensions.running == ExtensionCommandRef(entryID: entryID)
        {
            paletteCoordinator.hidePalette()
            return
        }
        runExtensionCommand(entry)
    }

    /// The link Copy Deeplink gives an extension row; extensions alone know their URL shape.
    func deepLink(forEntryID entryID: String, arguments: [String: String]) -> URL? {
        guard let ref = ExtensionCommandRef(entryID: entryID) else { return nil }
        return ExtensionDeepLink.url(
            extensionName: ref.extensionName, commandName: ref.commandName, arguments: arguments,
            scheme: AppURLScheme.current)
    }

    /// A `raycast://extensions/…` link: the same command the launcher would run, by slug.
    func runDeepLink(_ link: ExtensionDeepLink) {
        guard settings.raycastExtensionsEnabled else {
            core.showMessage(
                String(localized: "Extensions are disabled — enable them in Settings"), tone: .danger)
            return
        }
        guard let (owner, command) = extensions.resolve(link) else {
            core.showMessage(
                String(localized: "No installed extension provides '\(link.commandName)'"), tone: .danger)
            return
        }
        run(
            owner, command: command, arguments: link.arguments, fallbackText: link.fallbackText,
            launchType: link.launchType, launchContext: link.launchContext)
    }

    // MARK: - Managing one extension from the launcher

    func showStoreInstall(_ install: ExtensionDeepLink.StoreInstall) {
        paletteCoordinator.hidePalette(restoreFocus: false)
        settingsCoordinator.showSettings(
            tab: .extensions,
            handoff: settings.raycastExtensionsEnabled ? .installFromStore(install) : nil)
        if !settings.raycastExtensionsEnabled {
            core.showMessage(
                String(localized: "Extensions are disabled — enable them in Settings"), tone: .danger)
        }
    }

    func showExtensionSettings(for app: AppEntry) {
        guard let (owner, _) = extensions.resolve(app) else { return }
        showExtensionSettings(for: owner)
    }

    /// The palette hides before the dialog: it floats, and a sheet behind it is unreachable.
    func confirmUninstall(_ app: AppEntry) {
        guard let (owner, _) = extensions.resolve(app) else { return }
        confirmUninstall(owner)
    }

    func confirmUninstall(_ owner: InstalledExtension) {
        paletteCoordinator.hidePalette(restoreFocus: false)
        NSApp.activate(ignoringOtherApps: true)
        Task {
            guard await confirmsUninstall(owner) else { return }
            await extensions.uninstall(owner)
        }
    }

    /// The question alone, so Settings' process can ask it and leave the uninstall to the main app.
    func confirmsUninstall(_ owner: InstalledExtension) async -> Bool {
        await core.confirm(
            title: String(localized: "Uninstall \(owner.title)?"),
            message: String(
                localized: """
                    Removes the extension and everything it stored — its preferences, its cache \
                    and its own files. Its commands leave the launcher.
                    """),
            symbol: "trash", confirmTitle: String(localized: "Uninstall"))
    }

    /// Destructive: an orphaned support directory is an extension's own files, so it asks first.
    func confirmsCleanup(_ report: ExtensionCleanup.Report) async -> Bool {
        guard !report.isEmpty else { return false }
        let size = ExtensionCleanup.formatted(bytes: report.bytes)
        return await core.confirm(
            title: String(localized: "Clean up \(size)?"),
            message: String(
                localized: """
                    Removes build files left by an interrupted install, and the storage of \
                    extensions that are no longer installed. Installed extensions are untouched.
                    """),
            symbol: "trash", confirmTitle: String(localized: "Clean Up"))
    }

    /// What no index prunes: left behind, these key a shortcut or a rank to a vanished command.
    func removeExtensionReferences(entryIDs: [String]) {
        for entryID in entryIDs {
            let action = HotKeyAction.raycastExtensionCommand(entryID: entryID)
            if core.hotKeys.recordingAction == action { core.hotKeys.recordingAction = nil }
            core.hotKeys.setBinding(nil, for: action)
            core.launcherRanking.reset(itemKey: entryID)
        }
        core.favorites.remove(keys: Set(entryIDs))
        core.visibility.removeItemKeys(Set(entryIDs))
        core.aliases.removeKeys(Set(entryIDs))
    }

    /// A view command takes over the palette; a no-view command closes it and runs headless.
    func runExtensionCommand(
        _ app: AppEntry, arguments: [String: String] = [:], fallbackText: String? = nil,
        launchType: ExtensionLaunchType = .userInitiated,
        launchContext: [String: RenderValue] = [:]
    ) {
        guard let (owner, command) = extensions.resolve(app) else { return }
        run(
            owner, command: command, arguments: arguments, fallbackText: fallbackText,
            launchType: launchType, launchContext: launchContext)
    }

    private func run(
        _ owner: InstalledExtension, command: ExtensionCommand, arguments: [String: String],
        fallbackText: String? = nil, launchType: ExtensionLaunchType = .userInitiated,
        launchContext: [String: RenderValue] = [:]
    ) {
        let missing = extensions.storage.missingRequiredPreferences(
            extension: owner.manifest.name,
            schemas: owner.manifest.preferences + command.preferences)
        if launchType == .userInitiated, command.mode != .view, !missing.isEmpty {
            Task {
                guard
                    await core.confirm(
                        title: owner.manifest.title,
                        message: ExtensionLaunchError.missingPreferences(missing).localizedDescription,
                        symbol: "puzzlepiece.extension",
                        confirmTitle: String(localized: "Configure Extension"),
                        tone: .neutral, confirmRole: .standard),
                    extensions.isEnabled,
                    let installed = extensions.extensionNamed(owner.manifest.name)
                else { return }
                showExtensionSettings(for: installed)
            }
            return
        }
        switch command.mode {
        case .view:
            // Switch the palette over first, so the launching state is what the user sees.
            paletteCoordinator.navigate(to: .raycastExtensionCommand)
            // A shortcut fires while hidden, where a view command has nowhere to render.
            if !paletteCoordinator.isVisible {
                paletteCoordinator.showPalette(mode: .raycastExtensionCommand)
            }
            if let fallbackText, !fallbackText.isEmpty { palette.query = fallbackText }
        case .noView, .menuBar:
            // A no-view command's own HUD is the feedback, so the palette gets out of the way.
            if launchType == .userInitiated { paletteCoordinator.hidePalette(restoreFocus: false) }
        }
        Task {
            await extensions.run(
                owner, command: command, arguments: arguments, fallbackText: fallbackText,
                launchType: launchType, launchContext: launchContext)
        }
    }

    func menuBarIsEnabled(_ reference: ExtensionCommandRef) -> Bool {
        extensions.menuBarIsEnabled(reference)
    }

    func setMenuBarEnabled(_ enabled: Bool, reference: ExtensionCommandRef) {
        extensions.setMenuBarEnabled(enabled, reference: reference)
    }

    /// The native host owns the flag in its mode, so a late Raycast stop must not clear its Form.
    static func syncFormFlag(on palette: PaletteState, isForm: Bool) {
        guard palette.mode != .extensionCommand else { return }
        palette.showsExtensionForm = isForm
    }

    func syncPaletteFormState() {
        Self.syncFormFlag(on: palette, isForm: extensions.state.isForm)
    }

    /// ⌘↵ on a form submits its primary action; a field being edited owns the key instead.
    func formReturnActivates(commandOnly: Bool, isEditingField: Bool, isComposing: Bool) -> Bool {
        !isEditingField && !isComposing && commandOnly
    }

    /// The panel's ⌘↵ on a form: the primary action, as the screen's own activation fires it.
    func submitForm() {
        if case .needsPreferences = extensions.state {
            extensions.openPreferences(scope: "extension")
            return
        }
        guard case .rendered(let tree) = extensions.state else { return }
        let screen = RaycastExtensionScreen(tree: tree, query: palette.query)
        let actions = RaycastExtensionScreen.actions(
            in: screen.actionPanel(forItemAt: palette.selection))
        guard let handler = actions.first?.handler else { return }
        extensions.dispatch(handler: handler)
    }

    func isViewCommand(_ app: AppEntry) -> Bool {
        extensions.resolve(app)?.1.mode == .view
    }

    func commandArguments(for entry: AppEntry?) -> [ExtensionCommandArgument]? {
        guard let entry, entry.kind == .raycastExtensionCommand,
            let (_, command) = extensions.resolve(entry), !command.arguments.isEmpty
        else { return nil }
        return command.arguments
    }

    /// Escape past an empty search field: pop the extension's own stack, then leave the command.
    func exitExtensionScreen() {
        Task {
            if await extensions.popNavigation() { return }
            await extensions.stop()
            if !palette.pop() { paletteCoordinator.hidePalette() }
        }
    }

    /// `popToRoot()` from an extension — back to a fresh root search, command torn down.
    func popExtensionToRoot() {
        Task {
            await extensions.stop()
            palette.prepare(mode: .launcher)
        }
    }

    func showExtensionSettings(for owner: InstalledExtension) {
        paletteCoordinator.hidePalette(restoreFocus: false)
        settingsCoordinator.showSettings(
            tab: .extensions, revealing: .row(.extensionsInstalled, owner.manifest.name))
    }

    // MARK: - Host callbacks, routed here so the manager never touches a window itself

    var targetApp: NSRunningApplication? { paletteCoordinator.targetApp }

    /// `getApplications()` reports what the launcher itself indexes, so the two never disagree.
    var applicationURLs: [URL] { SearchScopes.appBundles(in: settings.searchScopes) }

    /// True while the palette is on screen — a toast has somewhere to render only then.
    var isPaletteVisible: Bool { paletteCoordinator.isVisible }

    func dismissForPaste() -> InjectionTarget? { paletteCoordinator.dismissForPaste() }

    func closeMainWindow() {
        paletteCoordinator.hidePalette(restoreFocus: false)
    }

    func reopenPalette(hasRunningCommand: Bool) {
        paletteCoordinator.showPalette(
            mode: hasRunningCommand ? .raycastExtensionCommand : .launcher, restoreAnyMode: true)
    }

    func clearSearchBar() {
        palette.query = ""
    }

    var extensionSearch: ExtensionSearchState.Screen? {
        guard palette.mode == .raycastExtensionCommand else { return nil }
        return ExtensionSearchState.Screen(query: palette.query, selection: palette.selection)
    }

    func showExtensionSearch(_ search: ExtensionSearchState.Screen, tree: RenderTree) {
        let count = RaycastExtensionScreen(tree: tree, query: search.query).items.count
        palette.query = search.query
        palette.selection = min(max(search.selection, 0), max(count - 1, 0))
    }

    /// Its own window: a no-view command closes the palette before the pill is done.
    func showHUD(_ message: String) {
        core.showMessage(message)
    }

    /// The dialog outranks the palette, so a view command keeps its screen behind it.
    func confirmExtensionAlert(_ alert: ExtensionAlert) async -> Bool {
        NSApp.activate(ignoringOtherApps: true)
        return await core.confirm(
            title: alert.title, message: alert.message,
            symbol: alert.isDestructive ? "exclamationmark.triangle" : "questionmark.circle",
            confirmTitle: alert.primaryTitle,
            tone: alert.isDestructive ? .danger : .neutral,
            confirmRole: alert.isDestructive ? .destructive : .standard,
            dismissTitle: alert.dismissTitle)
    }
}
