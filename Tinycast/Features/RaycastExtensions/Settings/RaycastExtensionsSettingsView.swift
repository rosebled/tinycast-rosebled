import SwiftUI

struct RaycastExtensionsSettingsView: View {
    nonisolated static let searchRows: [SettingsSearchEntry] = [
        .init(
            .extensionsExtensions, "Enable extensions",
            keywords: ["raycast", "third party", "javascript"]),
        .init(
            .extensionsInstall, "Search extensions",
            keywords: ["store", "browse", "install"]),
        .init(
            .extensionsInstall, "Install from GitHub",
            keywords: ["source", "build", "repository", "package manager", "pnpm", "npm", "yarn", "bun"]),
        .init(
            .extensionsInstall, "Import from Raycast",
            keywords: ["migrate", "existing"]),
        .init(
            .extensionsInstall, "Add from folder",
            keywords: ["local", "develop", "sideload"]),
        .init(
            group: .extensionsInstalled, "Installed extensions",
            keywords: [
                "library", "uninstall", "update", "preferences", "appearance", "alias", "shortcut"
            ]),
        .init(
            group: .extensionsCompatibility, "Compatibility",
            keywords: ["supported", "unsupported", "raycast api"]),
        .init(
            .extensionsStorage, "Leftover files",
            keywords: ["clean up", "disk", "reclaim", "cache"])
    ]

    @State private var state = RaycastExtensionsSettingsState()

    var body: some View {
        Form { RaycastExtensionsSettingsSections(state: state) }
            .formStyle(.grouped)
            .settingsScrollTarget(.extensions)
            .releasesFocusOnOutsideClick()
            .modifier(RaycastExtensionsSettingsModifier(state: state))
    }
}

/// Shared by the sections and their modifier, so each panel and task registers once.
@MainActor
@Observable
final class RaycastExtensionsSettingsState {
    var expanded: String?
    var filter = ""
    var importCandidates: ImportCandidates?
    var browsingStore = false
    var storeInstall: ExtensionDeepLink.StoreInstall?
    var installingFromGitHub = false
    var error: String?
    var updateError: String?
    /// Extensions Raycast has built that aren't here yet, refreshed whenever the pane appears.
    var pending: [RaycastImportCandidate] = []
    /// What a bulk import is doing, so a thirty-item batch reports rather than going quiet.
    var importProgress: (done: Int, total: Int)?
    var importSummary: String?
    /// What a cleanup would reclaim, rescanned whenever the installed set changes.
    var reclaimable = ExtensionCleanup.Report()

    /// Off-main: measuring walks a `node_modules`, which is tens of thousands of files.
    func measureReclaimable(library: RaycastExtensionLibrary) async {
        let installed = Set(library.installed.map(\.manifest.name))
        let roots = ExtensionCleanup.defaultRoots()
        reclaimable = await Task.detached(priority: .utility) {
            ExtensionCleanup.reclaimable(installed: installed, in: roots)
        }.value
    }

    func importAll(
        _ chosen: [InstalledExtension], library: RaycastExtensionLibrary, core: AppCore
    ) async {
        error = nil
        importSummary = nil
        importProgress = (0, chosen.count)
        let failed = await library.importAllFromRaycast(chosen) { done in
            self.importProgress = (done, chosen.count)
        }
        importProgress = nil
        await findPending(core: core, library: library)
        let imported = chosen.count - failed.count
        if failed.isEmpty {
            importSummary = String(localized: "Imported \(imported) extensions.")
        } else {
            importSummary = String(localized: "Imported \(imported); \(failed.count) failed.")
            error = String(localized: "Couldn't import \(failed.joined(separator: ", ")).")
        }
    }

    func findPending(core: AppCore, library: RaycastExtensionLibrary) async {
        guard core.settings.raycastExtensionsEnabled,
            ExtensionCatalog.raycastExtensionsDirectory() != nil
        else {
            pending = []
            return
        }
        pending = await library.raycastImportCandidates().filter { !$0.isInstalled }
    }
}

/// Panels and tasks applied once, not per section: the Form or the sections in the native Form.
struct RaycastExtensionsSettingsModifier: ViewModifier {
    @Bindable var state: RaycastExtensionsSettingsState
    @Environment(AppCore.self) private var core
    @Environment(RaycastExtensionLibrary.self) private var library
    @Environment(SettingsNavigationState.self) private var navigation

    func body(content: Content) -> some View {
        content
            .onExitCommand { NSApp.keyWindow?.makeFirstResponder(nil) }
            .onSubmit { NSApp.keyWindow?.makeFirstResponder(nil) }
            // By item: `isPresented` builds the panel from a snapshot taken before the write.
            .settingsEditorPanel(item: $state.importCandidates) { candidates in
                ExtensionImportPanel(
                    candidates: candidates.entries,
                    onImport: { chosen in
                        state.importCandidates = nil
                        Task { await state.importAll(chosen, library: library, core: core) }
                    },
                    onCancel: { state.importCandidates = nil })
            }
            .settingsEditorPanel(isPresented: $state.browsingStore) {
                ExtensionStorePanel(onClose: { state.browsingStore = false })
            }
            .settingsEditorPanel(item: $state.storeInstall) { install in
                ExtensionStorePanel(storeInstall: install, onClose: { state.storeInstall = nil })
            }
            .settingsEditorPanel(isPresented: $state.installingFromGitHub) {
                ExtensionGitHubPanel(onClose: { state.installingFromGitHub = false })
            }
            .onChange(of: navigation.scrollRequest, initial: true) {
                if case .row(.extensionsInstalled, let name)? = navigation.scrollRequest?.target {
                    (state.expanded, state.filter) = (name, "")
                }
            }
            .onChange(of: core.pendingRaycastStoreInstall, initial: true) { _, request in
                guard let request else { return }
                state.storeInstall = request
                core.pendingRaycastStoreInstall = nil
            }
            .onChange(of: library.installed.count) {
                Task { await state.measureReclaimable(library: library) }
            }
            .onChange(of: library.catalogRevision) { Task { await library.rescan() } }
            .task {
                await library.refresh()
                await state.measureReclaimable(library: library)
                await state.findPending(core: core, library: library)
                await library.checkForUpdates()
            }
    }
}

/// The pane's sections without their Form, for embedding beside the native pane in Debug.
struct RaycastExtensionsSettingsSections: View {
    @Environment(AppCore.self) private var core
    @Environment(RaycastExtensionLibrary.self) private var library
    @Bindable var state: RaycastExtensionsSettingsState

    var body: some View {
        @Bindable var settings = core.settings
        return Group {
            FeatureSwitchSection(
                anchor: .extensionsExtensions,
                enableTitle: "Enable extensions",
                enableSubtitle: "Run Raycast extensions natively.",
                // Enabling is consent to run third-party code, so the setter confirms.
                isEnabled: Binding(
                    get: { settings.raycastExtensionsEnabled },
                    set: { core.raycastExtensions.coordinator.setRaycastExtensionsEnabled($0) }),
                showsInLauncher: $settings.extensionsShowInLauncher,
                showsIcon: true)

            if settings.raycastExtensionsEnabled {
                RaycastBackupNotice.Guide(readNotice: core.raycastExtensions.showBackupNotice)
            }

            Group {
                install
                installedSection
                compatibility
            }
            .settingsEnabled(settings.raycastExtensionsEnabled)

            // Outside the enabled group: leftovers are on disk whether or not extensions are on.
            storage
        }
    }

    // MARK: - Compatibility

    private var compatibility: some View {
        Section {
            SettingsRow(
                title: String(localized: "What works"),
                subtitle: String(
                    localized: """
                        List, detail, form, grid, no-view and menu-bar commands, preferences, storage \
                        and OAuth.
                        """),
                subtitleLineLimit: 2
            ) {
                ExtensionSettingsIcon(systemName: "checkmark.circle")
            } trailing: {
                EmptyView()
            }
            SettingsRow(
                title: String(localized: "What doesn't, yet"),
                subtitle: String(localized: "Raycast's AI, browser and window services."),
                subtitleLineLimit: 2
            ) {
                ExtensionSettingsIcon(systemName: "xmark.circle")
            } trailing: {
                EmptyView()
            }
        } header: {
            SettingsSectionHeader(.extensionsCompatibility)
        }
    }

    // MARK: - The library

    private var installedSection: some View {
        Section {
            if !library.updates.isEmpty {
                updatesRow
            }
            if library.installed.isEmpty {
                Text("Nothing installed yet.")
                    .foregroundStyle(.secondary)
            } else {
                if library.installed.count > 3 {
                    SettingsFilterField(prompt: "Filter extensions…", query: $state.filter)
                }
                if matching.isEmpty {
                    Text("No extension matches \u{201C}\(state.filter)\u{201D}.")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                } else {
                    ForEach(matching) { installed in
                        let name = installed.manifest.name
                        ExtensionDisclosure(
                            installed: installed,
                            isExpanded: state.expanded == name,
                            isUpdating: library.updating.contains(name),
                            onToggle: { state.expanded = state.expanded == name ? nil : name },
                            onUpdate: library.updates[name] == nil ? nil : { update([name]) },
                            onUninstall: { uninstall(installed) })
                    }
                }
            }
        } header: {
            SettingsSectionHeader(anchor: .extensionsInstalled) {
                Text(
                    library.installed.isEmpty
                        ? LocalizedStringResource("extensions-installed-section", defaultValue: "Installed")
                        : "Installed (\(library.installed.count))")
            }
        } footer: {
            if let updateError = state.updateError {
                Label(updateError, systemImage: "exclamationmark.triangle")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
        }
    }

    /// Above the list as well as on each row, so a batch is one press.
    private var updatesRow: some View {
        SettingsRow(
            title: String(localized: "Updates available"),
            subtitle: listed(Array(library.updates.values)) + "."
        ) {
            ExtensionSettingsIcon(systemName: "arrow.down.circle")
        } trailing: {
            if library.updating.isEmpty {
                Button("Update All") { update(library.updates.keys.sorted()) }
            } else {
                ProgressView().controlSize(.small)
            }
        }
    }

    /// The question is asked here; the main app, which runs extensions, removes it.
    private func uninstall(_ installed: InstalledExtension) {
        Task {
            guard await core.raycastExtensions.coordinator.confirmsUninstall(installed) else { return }
            await library.uninstall(installed)
        }
    }

    private func update(_ names: [String]) {
        state.updateError = nil
        Task {
            let failed = await library.update(names)
            if !failed.isEmpty {
                state.updateError = String(localized: "Couldn't update \(failed.joined(separator: ", ")).")
            }
        }
    }

    private var matching: [InstalledExtension] {
        guard !state.filter.isEmpty else { return library.installed }
        return library.installed.filter { entry in
            entry.title.localizedCaseInsensitiveContains(state.filter)
                || entry.manifest.commands.contains {
                    $0.title.localizedCaseInsensitiveContains(state.filter)
                }
                || entry.manifest.widgets.contains { $0.title.localizedCaseInsensitiveContains(state.filter) }
        }
    }

    /// Rows rather than a menu: each route installs differently.
    private var install: some View {
        Section {
            SettingsRow(
                title: String(localized: "Search extensions"),
                subtitle: String(localized: "Ready-built from the Raycast Store."),
                searchTarget: .row(.extensionsInstall, String(localized: "Search extensions"))
            ) {
                ExtensionSettingsIcon(systemName: "magnifyingglass")
            } trailing: {
                Button("Search…") { state.browsingStore = true }
            }
            SettingsRow(
                title: String(localized: "Install from GitHub"),
                subtitle: String(localized: "Builds from source with your package manager."),
                searchTarget: .row(.extensionsInstall, String(localized: "Install from GitHub"))
            ) {
                ExtensionSettingsIcon(systemName: "hammer")
            } trailing: {
                Button("Install…") { state.installingFromGitHub = true }
            }
            // A state of this row, not a card: the same job as the button beside it.
            SettingsRow(
                title: String(localized: "Import from Raycast"), subtitle: importSubtitle,
                searchTarget: .row(.extensionsInstall, String(localized: "Import from Raycast"))
            ) {
                ExtensionSettingsIcon(systemName: "arrow.down.doc")
            } trailing: {
                if state.importProgress != nil {
                    ProgressView().controlSize(.small)
                } else {
                    Button("Import…", action: openImport)
                        .disabled(!raycastAvailable)
                    if !state.pending.isEmpty {
                        Button("Import All") {
                            Task {
                                await state.importAll(
                                    state.pending.map(\.installed), library: library, core: core)
                            }
                        }
                    }
                }
            }
            SettingsRow(
                title: String(localized: "Add from folder"),
                subtitle: String(localized: "A folder with package.json and built commands."),
                searchTarget: .row(.extensionsInstall, String(localized: "Add from folder"))
            ) {
                ExtensionSettingsIcon(systemName: "folder")
            } trailing: {
                Button("Choose…", action: addFolder)
            }
        } header: {
            SettingsSectionHeader(.extensionsInstall)
        } footer: {
            if let error = state.error {
                Label(error, systemImage: "exclamationmark.triangle")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
        }
    }

    /// An install cleans up after itself, so in normal use this row has nothing to offer.
    private var storage: some View {
        Section {
            SettingsRow(
                title: String(localized: "Leftover files"), subtitle: reclaimableSubtitle,
                searchTarget: .row(.extensionsStorage, String(localized: "Leftover files"))
            ) {
                ExtensionSettingsIcon(systemName: "internaldrive")
            } trailing: {
                Button("Clean Up…") {
                    Task {
                        if await core.raycastExtensions.coordinator.confirmsCleanup(state.reclaimable) {
                            let freed = await library.cleanUp()
                            core.showMessage(
                                freed.isEmpty
                                    ? String(localized: "Nothing to clean up")
                                    : String(
                                        localized:
                                            "Reclaimed \(ExtensionCleanup.formatted(bytes: freed.bytes))"))
                        }
                        await state.measureReclaimable(library: library)
                    }
                }
                .disabled(state.reclaimable.isEmpty)
            }
        } header: {
            SettingsSectionHeader(.extensionsStorage)
        }
    }

    private var reclaimableSubtitle: String {
        guard !state.reclaimable.isEmpty else { return String(localized: "Nothing to clean up.") }
        let size = ExtensionCleanup.formatted(bytes: state.reclaimable.bytes)
        return String(localized: "Reclaims \(size) from \(state.reclaimable.items) items.")
    }

    private var importSubtitle: String {
        if let importProgress = state.importProgress {
            return String(localized: "Importing \(importProgress.done) of \(importProgress.total)…")
        }
        if let importSummary = state.importSummary { return importSummary }
        guard raycastAvailable else {
            return String(localized: "No Raycast install found in ~/.config.")
        }
        guard !state.pending.isEmpty else {
            return String(localized: "Copies what Raycast has already built.")
        }
        let names = listed(state.pending.map(\.installed.title))
        return String(localized: "\(state.pending.count) not here yet — \(names).")
    }

    /// The first three in list order, then a count, so a long batch still fits one subtitle.
    private func listed(_ titles: [String]) -> String {
        let sorted = titles.sorted {
            $0.sortKey.localizedCaseInsensitiveCompare($1.sortKey) == .orderedAscending
        }
        let names = sorted.prefix(3).joined(separator: ", ")
        return sorted.count > 3 ? String(localized: "\(names) and \(sorted.count - 3) more") : names
    }

    private var raycastAvailable: Bool {
        ExtensionCatalog.raycastExtensionsDirectory() != nil
    }

    // MARK: - Adding

    private func openImport() {
        Task {
            state.importCandidates = ImportCandidates(
                entries: await library.raycastImportCandidates())
        }
    }

    private func addFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = true
        panel.prompt = String(localized: "Add")
        guard panel.runModal() == .OK else { return }
        Task {
            state.error = nil
            for url in panel.urls {
                do {
                    try await library.install(from: url)
                } catch {
                    state.error = error.localizedDescription
                }
            }
        }
    }

}

private struct ExtensionSettingsIcon: View {
    let systemName: String
    private let iconSize = Theme.Size.settingsRowIcon + Theme.Spacing.xs

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: Theme.Size.settingsRowIcon - Theme.Spacing.xs))
            .foregroundStyle(.primary)
            .frame(width: iconSize, height: iconSize)
    }
}

/// A summary row, and while open its settings on an inset card — separators and fill, never glass.
private struct ExtensionDisclosure: View {
    let installed: InstalledExtension
    let isExpanded: Bool
    let isUpdating: Bool
    let onToggle: () -> Void
    /// Nil unless the store has a newer version.
    let onUpdate: (() -> Void)?
    let onUninstall: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            summary
            if isExpanded {
                settings
                    .padding(.top, Theme.Spacing.lg)
            }
        }
    }

    private var summary: some View {
        SettingsRow(title: installed.title, subtitle: subtitle) {
            ExtensionIconView(
                resolved: installed.iconPath.map { ExtensionImage.Resolved(source: .file($0)) },
                size: Theme.Size.rowIcon)
        } trailing: {
            if isUpdating {
                ProgressView().controlSize(.small)
            } else if let onUpdate {
                Button("Update", action: onUpdate)
            }
            Button(action: onUninstall) {
                Image(systemName: "trash")
                    .foregroundStyle(Theme.Colors.destructive)
            }
            .buttonStyle(.plain)
            .help("Uninstall")
            .accessibilityLabel("Uninstall \(installed.title)")
            Image(systemName: "chevron.down")
                .rotationEffect(.degrees(isExpanded ? 180 : 0))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
        }
        // The whole row toggles: a `DisclosureGroup` would only respond to its chevron.
        .contentShape(.rect)
        .onTapGesture(perform: onToggle)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(
            isExpanded ? "Hide \(installed.title) settings" : "Configure \(installed.title)"
        )
        .id(SettingsTarget.row(.extensionsInstalled, installed.manifest.name))
    }

    /// One `Grid` for every run: separate grids size columns apart, stranding controls.
    private var settings: some View {
        Grid(
            alignment: .leading, horizontalSpacing: Theme.Spacing.lg,
            verticalSpacing: Theme.Spacing.md
        ) {
            // No heading: these two are one idea, and first so 19 commands can't bury them.
            if !installed.manifest.commands.isEmpty { ExtensionLauncherRow(installed: installed) }
            ExtensionIconRow(installed: installed)

            if !installed.manifest.preferences.isEmpty {
                rule
                heading(String(localized: "Preferences"))
                ForEach(
                    Array(installed.manifest.preferences.enumerated()), id: \.element.name
                ) { index, schema in
                    if index > 0 { rule }
                    ExtensionPreferenceRow(
                        extensionName: installed.manifest.name, schema: schema)
                }
            }

            if !installed.manifest.commands.isEmpty {
                rule
                heading(
                    installed.manifest.commands.count == 1
                        ? String(localized: "Command") : String(localized: "Commands"))
            }
            ForEach(Array(installed.manifest.commands.enumerated()), id: \.element.id) { index, command in
                if index > 0 { rule }
                CommandRows(installed: installed, command: command)
            }
            if !installed.manifest.widgets.isEmpty {
                rule
                heading(String(localized: "Widgets"))
                ForEach(Array(installed.manifest.widgets.enumerated()), id: \.element.id) { index, widget in
                    if index > 0 { rule }
                    ExtensionWidgetRow(installed: installed, widget: widget)
                    // The scheduler refuses a widget missing one of these, so they're set here.
                    ForEach(widget.preferences, id: \.name) { schema in
                        ExtensionPreferenceRow(
                            extensionName: installed.manifest.name, schema: schema,
                            indent: Theme.Spacing.lg)
                    }
                }
            }
        }
        // Indented under the row's icon, so the settings read as belonging to the row above them.
        .padding(.leading, Theme.Size.rowIcon + Theme.Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func heading(_ title: String) -> some View {
        GridRow {
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(.tertiary)
                .gridCellColumns(2)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, Theme.Spacing.xs)
        }
    }

    private var rule: some View {
        GridRow {
            Divider()
                .gridCellColumns(2)
        }
    }

    private var subtitle: String {
        let count = installed.manifest.commands.count
        // A widgets-only extension has no launcher entries to count.
        let commands =
            count == 0 && !installed.manifest.widgets.isEmpty
            ? String(localized: "Widgets") : String(localized: "\(count) commands")
        let author = installed.manifest.author
        return author.isEmpty ? commands : "\(commands) · \(author)"
    }
}

private struct SettingsCardRow<Control: View>: View {
    /// Wide enough for a path field, and the trailing edge every control in the column shares.
    static var controlWidth: CGFloat { 200 }

    let title: String
    var detail: String?
    /// Leading inset for a row that belongs to the row above it, rather than to the run.
    var indent: CGFloat = 0
    /// A short fact about the row, beside its name rather than in the control column.
    var badge: String?
    /// `nil` lets a pair of 120pt fields size themselves; other rows keep the shared 200pt slot.
    var controlWidth: CGFloat? = Self.controlWidth
    @ViewBuilder var control: Control

    var body: some View {
        GridRow(alignment: .center) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                HStack(spacing: Theme.Spacing.sm) {
                    Text(title)
                    if let badge {
                        Text(badge)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, Theme.Spacing.xs)
                            .padding(.vertical, 1)
                            .background(Theme.Colors.controlSurface, in: .capsule)
                    }
                }
                if let detail, !detail.isEmpty {
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.leading, indent)
            .frame(maxWidth: .infinity, alignment: .leading)
            .gridColumnAlignment(.leading)
            // One width for every control: else a toggle, a pop-up and a field end apart.
            control
                .frame(width: controlWidth, alignment: .trailing)
                .gridColumnAlignment(.trailing)
        }
        .padding(.vertical, Theme.Spacing.xxs)
    }
}

private struct CommandRows: View {
    let installed: InstalledExtension
    let command: ExtensionCommand
    @Environment(RaycastExtensionLibrary.self) private var library
    @Environment(AppSettings.self) private var settings
    @Environment(VisibilityStore.self) private var visibility

    /// A fact about the command, so it sits by the name as a badge rather than a warning colour.
    private var badge: String? { command.mode == .menuBar ? String(localized: "Menu Bar") : nil }

    private var reference: ExtensionCommandRef {
        ExtensionCommandRef(extensionName: installed.manifest.name, commandName: command.name)
    }

    var body: some View {
        let entry = installed.launcherEntry(for: command)
        let isVisible = visibility.isItemVisible(entry)
        SettingsCardRow(
            title: command.title, detail: command.description, badge: badge, controlWidth: nil
        ) {
            HStack(spacing: Theme.Spacing.lg) {
                // Hidden or unpublished commands never reach rank, so typing here would match nothing.
                AliasField(entry: entry)
                    .settingsEnabled(settings.extensionsShowInLauncher && isVisible)
                // Per command, not per extension: a shortcut has to land on one thing to run.
                ShortcutRecorder(action: .raycastExtensionCommand(entryID: entry.id))
                LauncherVisibilityToggle(entry: entry)
            }
        }
        if command.mode == .menuBar {
            SettingsCardRow(title: String(localized: "Show in menu bar"), indent: Theme.Spacing.lg) {
                Toggle(
                    "Show in menu bar",
                    isOn: Binding(
                        get: { library.menuBarIsEnabled(reference) },
                        set: { library.setMenuBarEnabled($0, reference: reference) })
                )
                .labelsHidden()
            }
        }
        // Indented under its command: at the same inset the association is reading order.
        ForEach(command.preferences, id: \.name) { schema in
            ExtensionPreferenceRow(
                extensionName: installed.manifest.name, schema: schema, indent: Theme.Spacing.lg)
        }
        // The same predicate the scheduler runs on: an unparseable interval gets no toggle.
        if ExtensionRefreshPolicy.isSchedulable(mode: command.mode, interval: command.interval),
            let schedule = command.intervalRaw
        {
            ExtensionRefreshRow(
                extensionName: installed.manifest.name, command: command, schedule: schedule,
                indent: Theme.Spacing.lg)
        }
    }
}

/// One `no-view` command's background refresh: Raycast's interval preference, stored locally.
private struct ExtensionRefreshRow: View {
    let extensionName: String
    let command: ExtensionCommand
    let schedule: String
    var indent: CGFloat = 0
    @Environment(RaycastExtensionLibrary.self) private var library

    private static let relative: RelativeDateTimeFormatter = {
        let formatter = RelativeDateTimeFormatter()
        formatter.dateTimeStyle = .named
        return formatter
    }()

    var body: some View {
        let info = library.backgroundInfo(extension: extensionName, command: command.name)
        SettingsCardRow(
            title: String(localized: "Background refresh"), detail: detail(for: info), indent: indent
        ) {
            Toggle(
                "",
                isOn: Binding(
                    get: { info.backgroundEnabled }, set: { setEnabled($0) })
            )
            .labelsHidden()
        }
    }

    private func detail(for info: ExtensionCommandMetadata) -> String {
        var detail = String(localized: "Every \(schedule).")
        if let lastRun = info.lastRun {
            let when = Self.relative.localizedString(for: lastRun, relativeTo: Date())
            detail += " " + String(localized: "Last refresh \(when).")
        } else {
            detail += " " + String(localized: "Hasn't refreshed yet.")
        }
        if let error = info.lastError {
            detail += " " + String(localized: "Last error: \(ExtensionRefreshPolicy.headline(error)).")
        }
        return detail
    }

    private func setEnabled(_ enabled: Bool) {
        library.setBackgroundEnabled(enabled, extension: extensionName, command: command.name)
    }
}

/// Hides one extension's commands: an import can add hundreds, and the global switch is too blunt.
private struct ExtensionLauncherRow: View {
    let installed: InstalledExtension
    @Environment(VisibilityStore.self) private var visibility

    var body: some View {
        let entries = installed.manifest.commands.map(installed.launcherEntry)
        let visibleCount = entries.count(where: visibility.isItemVisible)
        SettingsCardRow(
            title: String(localized: "Show in launcher"),
            detail: detail(visible: visibleCount, of: entries.count)
        ) {
            // A closure, not `set: setVisible`: an actor-isolated method as a setter crashes IRGen.
            Toggle(
                "",
                isOn: Binding(
                    get: { visibleCount > 0 },
                    set: { visible in entries.forEach { visibility.setItemVisible(visible, for: $0) } })
            )
            .labelsHidden()
        }
    }

    private func detail(visible: Int, of total: Int) -> String? {
        switch visible {
        case 0: String(localized: "Hidden. Shortcuts still work.")
        case total: nil
        default: String(localized: "\(visible) of \(total) commands.")
        }
    }
}

private struct ExtensionIconRow: View {
    let installed: InstalledExtension
    @Environment(RaycastExtensionLibrary.self) private var library
    @State private var picking = false

    /// From the store, not the manager: picking publishes there, so both observe it.
    private var appearance: ExtensionAppearance? {
        library.appearance(for: installed.manifest.name)
    }

    var body: some View {
        SettingsCardRow(
            title: String(localized: "Launcher icon"),
            detail: appearance == nil ? nil : String(localized: "Custom icon.")
        ) {
            HStack(spacing: Theme.Spacing.md) {
                preview
                Button("Change…") { picking = true }
                    .popover(isPresented: $picking, arrowEdge: .bottom) {
                        ExtensionAppearancePicker(
                            current: appearance ?? .fallback,
                            isCustom: appearance != nil,
                            onPick: { library.setAppearance($0, for: installed.manifest.name) },
                            onReset: {
                                library.setAppearance(nil, for: installed.manifest.name)
                            })
                    }
            }
        }
    }

    @ViewBuilder
    private var preview: some View {
        if let appearance {
            SymbolTile(symbol: appearance.symbol, side: Theme.Size.rowIcon)
        } else {
            ExtensionIconView(
                resolved: installed.iconPath.map { ExtensionImage.Resolved(source: .file($0)) },
                size: Theme.Size.rowIcon)
        }
    }
}

/// One preference control, stored so a command reads it through `getPreferenceValues()`.
private struct ExtensionPreferenceRow: View {
    let extensionName: String
    let schema: ExtensionPreferenceSchema
    var indent: CGFloat = 0
    @Environment(RaycastExtensionLibrary.self) private var library
    @State private var text: String = ""
    @State private var flag: Bool = false

    var body: some View {
        SettingsCardRow(title: schema.displayTitle, detail: detail, indent: indent) {
            control
        }
        .onAppear(perform: load)
    }

    private var detail: String? {
        let description = schema.description ?? ""
        guard schema.required else { return description }
        let requirement = String(localized: "Required.")
        return description.isEmpty ? requirement : description + " " + requirement
    }

    @ViewBuilder
    private var control: some View {
        switch schema.kind {
        case .checkbox:
            Toggle(schema.label ?? "", isOn: $flag)
                .labelsHidden()
                .onChange(of: flag) { _, value in
                    library.setPreference(
                        extension: extensionName, key: schema.name, value: .bool(value))
                }
        case .dropdown:
            Picker("", selection: $text) {
                ForEach(schema.options, id: \.value) { option in
                    Text(option.title).tag(option.value)
                }
            }
            .labelsHidden()
            .onChange(of: text) { _, value in save(value) }
        case .password:
            SecureField("", text: $text, prompt: schema.placeholder.map(Text.init))
                .textFieldStyle(.roundedBorder)
                .labelsHidden()
                .pointerStyle(.horizontalText)
                .onChange(of: text) { _, value in save(value) }
        case .file, .directory, .appPicker:
            HStack(spacing: Theme.Spacing.sm) {
                Text(text.isEmpty ? String(localized: "Not set") : (text as NSString).lastPathComponent)
                    .foregroundStyle(text.isEmpty ? .secondary : .primary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Button("Choose…", action: choosePath)
            }
        case .textfield:
            TextField("", text: $text, prompt: schema.placeholder.map(Text.init))
                .textFieldStyle(.roundedBorder)
                .labelsHidden()
                .pointerStyle(.horizontalText)
                .onChange(of: text) { _, value in save(value) }
        }
    }

    private func load() {
        let value =
            library.preference(extension: extensionName, key: schema.name)
            ?? schema.effectiveDefault
        text = value.stringValue
        flag = value.boolValue
    }

    private func save(_ value: String) {
        library.setPreference(extension: extensionName, key: schema.name, value: .string(value))
    }

    private func choosePath() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = schema.kind != .directory
        panel.canChooseDirectories = schema.kind == .directory
        if schema.kind == .appPicker {
            panel.directoryURL = URL(fileURLWithPath: "/Applications")
            panel.allowedContentTypes = [.application]
        }
        guard panel.runModal() == .OK, let url = panel.url else { return }
        text = url.path
        save(url.path)
    }
}

struct RaycastImportCandidate: Identifiable {
    let installed: InstalledExtension
    let isInstalled: Bool

    var id: String { installed.id }
}

struct ImportCandidates: Identifiable {
    let id = UUID()
    let entries: [RaycastImportCandidate]
}

/// Anything not already built starts selected, so the common case is one press.
private struct ExtensionImportPanel: View {
    let candidates: [RaycastImportCandidate]
    let onImport: ([InstalledExtension]) -> Void
    let onCancel: () -> Void
    @State private var chosen: Set<String> = []
    @State private var seeded = false
    @State private var filter = ""

    private var fresh: [RaycastImportCandidate] { candidates.filter { !$0.isInstalled } }

    private var matching: [RaycastImportCandidate] {
        guard !filter.isEmpty else { return candidates }
        return candidates.filter {
            $0.installed.title.localizedCaseInsensitiveContains(filter)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
            ExtensionSettingsEditorHeader(
                title: String(localized: "Import from Raycast"), subtitle: subtitle)

            if candidates.count > 6 {
                SettingsFilterField(prompt: "Filter…", query: $filter)
            }

            ScrollView {
                VStack(spacing: 0) {
                    ForEach(matching) { candidate in
                        // AppKit aligns a checkbox to its label's first baseline.
                        HStack(spacing: Theme.Spacing.md) {
                            Toggle("", isOn: binding(for: candidate))
                                .labelsHidden()
                            ExtensionIconView(
                                resolved: candidate.installed.iconPath.map {
                                    ExtensionImage.Resolved(source: .file($0))
                                }, size: Theme.Size.rowIcon)
                            VStack(alignment: .leading, spacing: 0) {
                                Text(candidate.installed.title)
                                Text(detail(for: candidate))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, Theme.Spacing.xs)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(.rect)
                        .onTapGesture { binding(for: candidate).wrappedValue.toggle() }
                    }
                }
                .hideNativeScrollers()
            }
            .overflowFade()
            .thinScrollbar()
            .frame(minHeight: 220, maxHeight: 360)

            HStack {
                // Reads against what is selected, so it is never a button that does nothing.
                Button(allChosen ? "Deselect All" : "Select All") {
                    chosen = allChosen ? [] : Set(candidates.map(\.installed.manifest.name))
                }
                .buttonStyle(
                    ExtensionSettingsEditorButtonStyle(role: .standard, fillsWidth: false)
                )
                .disabled(candidates.isEmpty)
                Spacer()
                Button("Cancel", action: onCancel)
                    .buttonStyle(ExtensionSettingsEditorButtonStyle(role: .cancel))
                    .keyboardShortcut(.cancelAction)
                Button(chosen.isEmpty ? "Import" : "Import (\(chosen.count))") {
                    onImport(
                        candidates.map(\.installed).filter { chosen.contains($0.manifest.name) })
                }
                .buttonStyle(ExtensionSettingsEditorButtonStyle(role: .primary))
                .keyboardShortcut(.defaultAction)
                .disabled(chosen.isEmpty)
            }
        }
        .padding(Theme.Spacing.dialogInset)
        .frame(width: Theme.Size.editorSheetWidth)
        .extensionSettingsEditorPanelSurface()
        .onAppear {
            // Once: re-seeding on every render would fight the user's own deselection.
            guard !seeded else { return }
            seeded = true
            chosen = Set(fresh.map(\.installed.manifest.name))
        }
    }

    private var allChosen: Bool { chosen.count == candidates.count }

    private var subtitle: String {
        guard !candidates.isEmpty else {
            return String(localized: "No built extensions found in ~/.config/raycast/extensions.")
        }
        guard !fresh.isEmpty else {
            return String(
                localized: """
                    Everything Raycast has built is already here. Import one again to update it.
                    """)
        }
        return String(
            localized: """
                The \(fresh.count) you don't have yet are already ticked. Ticking one you have \
                updates it.
                """)
    }

    private func detail(for candidate: RaycastImportCandidate) -> String {
        let count = candidate.installed.manifest.commands.count
        return candidate.isInstalled
            ? String(localized: "\(count) commands · installed — tick to update")
            : String(localized: "\(count) commands")
    }

    private func binding(for candidate: RaycastImportCandidate) -> Binding<Bool> {
        Binding(
            get: { chosen.contains(candidate.installed.manifest.name) },
            set: { isOn in
                if isOn {
                    chosen.insert(candidate.installed.manifest.name)
                } else {
                    chosen.remove(candidate.installed.manifest.name)
                }
            })
    }
}

extension InstalledExtension {
    /// The entry `VisibilityStore` and `AliasStore` key on: only its id is read, never its row.
    fileprivate func launcherEntry(for command: ExtensionCommand) -> AppEntry {
        AppEntry(
            id: ExtensionCommandRef(extensionName: manifest.name, commandName: command.name).entryID,
            name: command.title, url: directory, bundleID: nil, kind: .raycastExtensionCommand)
    }
}

extension String {
    /// Sorts on the first letter: "(Basic) Bookmarks" otherwise leads on its bracket.
    fileprivate var sortKey: String {
        String(drop { !$0.isLetter && !$0.isNumber })
    }
}
