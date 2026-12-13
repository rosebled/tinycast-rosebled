import AppKit
import os

/// Runs widget cards one session at a time, each shut down once settled, so idle cards hold no JS.
@MainActor
@Observable
final class ExtensionWidgetManager: ExtensionRuntimeDelegate {
    /// One card as a surface draws it: its placement and whatever its last run left.
    struct Card: Identifiable, Equatable {
        var id: UUID
        var extensionName: String
        var widgetName: String
        var span: Int
        var content: ExtensionWidgetContent?
        var error: String?
        var isRefreshing: Bool
    }

    /// What a click asks a session to run once it has rendered.
    enum Activation: Sendable, Equatable {
        case card
        case item(String)
        case togglePlayback
        case next
        case previous
    }

    private let store: ExtensionWidgetStore
    private let storage: ExtensionStorage
    private let supportDirectory: URL
    private let executionTimeout: Duration
    private let makeExecution:
        (InstalledExtension, ExtensionWidget, ExtensionLaunchType) -> ExtensionMenuBarManager
            .Execution?
    private let onError: (String, InstalledExtension, Bool) -> Void

    @ObservationIgnored private var installed: [InstalledExtension] = []
    @ObservationIgnored private var requests: [Request] = []
    @ObservationIgnored private var active: Session?
    @ObservationIgnored private var runTask: Task<Void, Never>?
    @ObservationIgnored private var deadlineTask: Task<Void, Never>?
    @ObservationIgnored private var refreshTask: Task<Void, Never>?
    @ObservationIgnored private var sleepObserver: NotificationToken?
    @ObservationIgnored private var wakeObserver: NotificationToken?

    private var refreshing: Set<UUID> = []

    private struct Request {
        let placementID: UUID
        var activation: Activation?
        var isInteractive = false
    }

    private enum Event {
        case rendered
        case finished
        case failed(String)
    }

    private final class Session {
        let id = UUID().uuidString
        let request: Request
        let placement: ExtensionWidgetPlacement
        let owner: InstalledExtension
        let widget: ExtensionWidget
        let bundle: URL
        let execution: ExtensionMenuBarManager.Execution
        let events: AsyncStream<Event>
        let sink: AsyncStream<Event>.Continuation
        var latest: RenderTree?
        var hasRendered = false
        var failure: String?

        var runtime: ExtensionRuntime { execution.runtime }
        var placementID: UUID { placement.id }

        init(
            request: Request, placement: ExtensionWidgetPlacement, owner: InstalledExtension,
            widget: ExtensionWidget, bundle: URL, execution: ExtensionMenuBarManager.Execution
        ) {
            self.request = request
            self.placement = placement
            self.owner = owner
            self.widget = widget
            self.bundle = bundle
            self.execution = execution
            (events, sink) = AsyncStream.makeStream(of: Event.self)
        }

        /// Settled: drew nothing, or drew a root that is no longer loading.
        var isSettled: Bool {
            hasRendered && latest?.activeRoot?.bool("isLoading") != true
        }
    }

    init(
        storage: ExtensionStorage, store: ExtensionWidgetStore, supportDirectory: URL,
        executionTimeout: Duration = .seconds(30),
        makeExecution: @escaping (InstalledExtension, ExtensionWidget, ExtensionLaunchType) ->
            ExtensionMenuBarManager.Execution?,
        onError: @escaping (String, InstalledExtension, Bool) -> Void
    ) {
        self.storage = storage
        self.store = store
        self.supportDirectory = supportDirectory
        self.executionTimeout = executionTimeout
        self.makeExecution = makeExecution
        self.onError = onError
        observeSleep()
    }

    // MARK: - The read surface

    /// Placements in row order, each with its last frame. A card draws before any JavaScript runs.
    var cards: [Card] {
        store.placements.map { placement in
            let snapshot = store.snapshot(for: placement.id)
            return Card(
                id: placement.id, extensionName: placement.extensionName,
                widgetName: placement.widgetName, span: placement.span,
                content: snapshot?.content, error: snapshot?.error,
                isRefreshing: refreshing.contains(placement.id))
        }
    }

    // MARK: - The row

    func synchronize(_ installed: [InstalledExtension]) {
        self.installed = installed
        // An update can drop a widget, an uninstall its extension; neither may leave a dead card.
        let dropped = Set(
            store.placements.filter { placement in
                installed.first(where: { $0.manifest.name == placement.extensionName })?
                    .widget(named: placement.widgetName) == nil
            }.map(\.id))
        if !dropped.isEmpty {
            requests.removeAll { dropped.contains($0.placementID) }
            if let active, dropped.contains(active.placementID) { end(active, error: nil) }
            for id in dropped { store.remove(id) }
        }
        store.retainSnapshots(matching: digests())
        scheduleRefresh()
    }

    func setVisible(_ visible: Bool) {
        guard visible else { return }
        let now = Date()
        for placement in store.placements where isDue(placement, now: now) {
            enqueue(Request(placementID: placement.id))
        }
    }

    func remove(extensionName: String) {
        let removed = Set(
            store.placements.filter { $0.extensionName == extensionName }.map(\.id))
        guard !removed.isEmpty else { return }
        requests.removeAll { removed.contains($0.placementID) }
        if let active, removed.contains(active.placementID) { end(active, error: nil) }
        store.removeAll(extension: extensionName)
        scheduleRefresh()
    }

    /// A click: the card's primary action when `itemID` is nil, else that item's.
    func perform(placementID: UUID, itemID: String?) {
        perform(placementID: placementID, activation: itemID.map(Activation.item) ?? .card)
    }

    /// The media card's play/pause, next and previous controls.
    func perform(placementID: UUID, activation: Activation) {
        enqueue(Request(placementID: placementID, activation: activation, isInteractive: true))
    }

    func stop() {
        suspend()
        installed = []
        sleepObserver = nil
        wakeObserver = nil
    }

    /// Drops every run and the schedule but keeps the row, so waking can pick up where it left off.
    private func suspend() {
        refreshTask?.cancel()
        refreshTask = nil
        requests.removeAll()
        if let active { end(active, error: nil, resume: false) }
    }

    private func observeSleep() {
        let center = NSWorkspace.shared.notificationCenter
        let sleep = center.addObserver(
            forName: NSWorkspace.willSleepNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.suspend() }
        }
        let wake = center.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.scheduleRefresh() }
        }
        sleepObserver = NotificationToken(sleep, center: center)
        wakeObserver = NotificationToken(wake, center: center)
    }

    // MARK: - Running a card

    /// A click replaces anything queued for its card and goes first; a refresh never displaces one.
    private func enqueue(_ request: Request) {
        if request.isInteractive {
            requests.removeAll { $0.placementID == request.placementID }
            requests.insert(request, at: 0)
        } else {
            guard active?.placementID != request.placementID,
                !requests.contains(where: { $0.placementID == request.placementID })
            else { return }
            requests.append(request)
        }
        runNext()
    }

    private func runNext() {
        guard active == nil, !requests.isEmpty else { return }
        let request = requests.removeFirst()
        guard let placement = store.placements.first(where: { $0.id == request.placementID }),
            let owner = installed.first(where: { $0.manifest.name == placement.extensionName }),
            let widget = owner.widget(named: placement.widgetName)
        else {
            runNext()
            return
        }
        let schemas = owner.manifest.preferences + widget.preferences
        let missing = storage.missingRequiredPreferences(
            extension: owner.manifest.name, schemas: schemas)
        guard missing.isEmpty, let bundle = owner.bundleURL(for: widget),
            let execution = makeExecution(
                owner, widget, request.isInteractive ? .userInitiated : .background)
        else {
            let message =
                missing.isEmpty
                ? ExtensionLaunchError.notBuilt(widget.title).localizedDescription
                : ExtensionLaunchError.missingPreferences(missing).localizedDescription
            fail(placement, owner: owner, message: message, isInteractive: request.isInteractive)
            runNext()
            return
        }
        execution.runtime.setDelegate(self)
        let session = Session(
            request: request, placement: placement, owner: owner, widget: widget, bundle: bundle,
            execution: execution)
        active = session
        refreshing.insert(placement.id)
        scheduleRefresh()
        armDeadline(session)
        runTask = Task { [weak self] in await self?.run(session) }
    }

    private func run(_ session: Session) async {
        let support = supportDirectory.appendingPathComponent(
            ExtensionCatalog.safeName(session.owner.manifest.name))
        do {
            let bundle = session.bundle
            let code = try await Task.detached(priority: .utility) {
                try FileManager.default.createDirectory(
                    at: support, withIntermediateDirectories: true)
                return try String(contentsOf: bundle, encoding: .utf8)
            }.value
            guard isCurrent(session) else { return }
            try await session.runtime.boot(config: .current(supportDirectory: support))
            guard isCurrent(session) else { return }
            await session.runtime.start(
                session: session.id, code: code, file: session.bundle, mode: .view,
                context: launchContext(session, support: support))
        } catch {
            end(session, error: error.localizedDescription)
            return
        }

        guard await wait(session, until: { $0.isSettled }),
            var frame = decode(session)
        else { return }
        if let activation = session.request.activation {
            guard let handler = frame.actions?.handler(for: activation) else {
                end(session, error: String(localized: "This widget changed. Try again."))
                return
            }
            armDeadline(session)
            await session.runtime.dispatch(
                session: session.id, handler: handler, payload: "[]", completesSession: true)
            guard await wait(session, until: { _ in false }, orFinish: true) else { return }
            // A finished handler's last setState commits on a later React tick.
            await session.runtime.drainHostCalls()
            try? await Task.sleep(for: .milliseconds(50))
            guard isCurrent(session),
                await wait(session, until: { $0.isSettled }),
                let after = decode(session)
            else { return }
            frame = after
        }
        store.record(
            content: frame.content, error: nil, digest: Self.digest(of: session.owner), now: Date(),
            for: session.placementID)
        end(session, error: nil)
    }

    /// False once the session failed or was torn down.
    private func wait(
        _ session: Session, until condition: (Session) -> Bool, orFinish: Bool = false
    ) async -> Bool {
        if let failure = session.failure {
            end(session, error: failure)
            return false
        }
        if condition(session) { return isCurrent(session) }
        for await event in session.events {
            guard isCurrent(session) else { return false }
            switch event {
            case .failed(let message):
                end(session, error: message)
                return false
            case .finished where orFinish:
                return true
            case .finished, .rendered:
                if condition(session) { return true }
            }
        }
        return false
    }

    private func decode(_ session: Session) -> (
        content: ExtensionWidgetContent?, actions: ExtensionWidgetActions?
    )? {
        guard let root = session.latest?.activeRoot else { return (nil, nil) }
        guard let content = ExtensionWidgetContent(node: root) else {
            end(session, error: String(localized: "A widget must render one of the Widget templates."))
            return nil
        }
        do {
            return (content, try ExtensionWidgetActions(node: root))
        } catch {
            end(session, error: error.localizedDescription)
            return nil
        }
    }

    private func isCurrent(_ session: Session) -> Bool {
        !Task.isCancelled && active?.id == session.id
    }

    private func launchContext(_ session: Session, support: URL) -> ExtensionLaunchContext {
        let schemas = session.owner.manifest.preferences + session.widget.preferences
        return ExtensionLaunchContext(
            extensionName: session.owner.manifest.name,
            extensionTitle: session.owner.title,
            commandName: session.widget.name,
            commandMode: .view,
            assetsPath: session.owner.assetsPath,
            supportPath: support.path,
            preferences: storage.resolvedPreferences(
                extension: session.owner.manifest.name, schemas: schemas),
            caches: storage.caches(extension: session.owner.manifest.name),
            arguments: [:],
            fallbackText: nil,
            launchType: .background,
            isDarkAppearance: NSApp.effectiveAppearance.isDark)
    }

    private func end(_ session: Session, error: String?, resume: Bool = true) {
        guard active?.id == session.id else { return }
        if let error {
            store.record(
                content: nil, error: error, digest: Self.digest(of: session.owner), now: Date(),
                for: session.placementID)
        }
        deadlineTask?.cancel()
        deadlineTask = nil
        runTask?.cancel()
        runTask = nil
        active = nil
        refreshing.remove(session.placementID)
        session.sink.finish()
        session.execution.stop()
        session.runtime.shutdown()
        storage.flush()
        store.flush()
        // Torn down first, so a callback that re-enters the manager finds no session to end twice.
        if let error, session.request.isInteractive { onError(error, session.owner, false) }
        guard resume else { return }
        scheduleRefresh()
        runNext()
    }

    /// A row the card alone can report: it is never shown, so a failure only reaches the snapshot.
    private func fail(
        _ placement: ExtensionWidgetPlacement, owner: InstalledExtension, message: String,
        isInteractive: Bool
    ) {
        store.record(
            content: nil, error: message, digest: Self.digest(of: owner), now: Date(),
            for: placement.id)
        if isInteractive { onError(message, owner, false) }
    }

    private func armDeadline(_ session: Session) {
        deadlineTask?.cancel()
        let timeout = executionTimeout
        deadlineTask = Task { [weak self] in
            do { try await Task.sleep(for: timeout) } catch { return }
            guard let self, self.active?.id == session.id else { return }
            self.deadlineTask = nil
            self.end(session, error: String(localized: "The widget timed out."))
        }
    }

    // MARK: - Scheduling

    /// A card with no interval has no schedule: it runs when the row appears or a click asks.
    private func scheduleRefresh() {
        refreshTask?.cancel()
        refreshTask = nil
        guard let next = dueDates().values.min() else { return }
        refreshTask = Task { [weak self] in
            do {
                try await Task.sleep(
                    for: .seconds(max(0, next.timeIntervalSinceNow)), tolerance: .seconds(1))
            } catch { return }
            guard !Task.isCancelled, let self else { return }
            let now = Date()
            for (id, date) in self.dueDates() where date <= now {
                self.enqueue(Request(placementID: id))
            }
            self.scheduleRefresh()
        }
    }

    private func dueDates() -> [UUID: Date] {
        var dates: [UUID: Date] = [:]
        let now = Date()
        let busy = Set(requests.map(\.placementID) + [active?.placementID].compactMap { $0 })
        for placement in store.placements where !busy.contains(placement.id) {
            guard let widget = widget(for: placement), let interval = widget.interval else {
                continue
            }
            let snapshot = store.snapshot(for: placement.id)
            dates[placement.id] = ExtensionRefreshPolicy.nextDue(
                lastRun: snapshot?.lastRun, now: now, interval: interval,
                consecutiveFailures: snapshot?.consecutiveFailures ?? 0,
                entryID: placement.id.uuidString)
        }
        return dates
    }

    private func isDue(_ placement: ExtensionWidgetPlacement, now: Date) -> Bool {
        guard let snapshot = store.snapshot(for: placement.id) else { return true }
        guard let interval = widget(for: placement)?.interval else { return false }
        return ExtensionRefreshPolicy.nextDue(
            lastRun: snapshot.lastRun, now: now, interval: interval,
            consecutiveFailures: snapshot.consecutiveFailures,
            entryID: placement.id.uuidString) <= now
    }

    private func widget(for placement: ExtensionWidgetPlacement) -> ExtensionWidget? {
        installed.first { $0.manifest.name == placement.extensionName }?
            .widget(named: placement.widgetName)
    }

    /// The build a frame came from: the directory's install time, else the manifest's own.
    private func digests() -> [UUID: String] {
        var digests: [UUID: String] = [:]
        for placement in store.placements {
            guard let owner = installed.first(where: { $0.manifest.name == placement.extensionName })
            else { continue }
            digests[placement.id] = Self.digest(of: owner)
        }
        return digests
    }

    private static func digest(of owner: InstalledExtension) -> String {
        if let installedAt = owner.installedAt {
            return String(installedAt.timeIntervalSinceReferenceDate)
        }
        let manifest = owner.directory.appending(path: "package.json")
        let modified = try? manifest.resourceValues(forKeys: [.contentModificationDateKey])
        return String(
            modified?.contentModificationDate?.timeIntervalSinceReferenceDate ?? 0)
    }

    // MARK: - ExtensionRuntimeDelegate

    func runtime(_ runtime: ExtensionRuntime, session id: String, didRender tree: RenderTree) {
        guard let session = active, session.id == id else { return }
        if let root = tree.activeRoot, !root.type.hasPrefix("Widget.") {
            fail(session, String(localized: "A widget must render one of the Widget templates."))
            return
        }
        session.latest = tree
        session.hasRendered = true
        session.sink.yield(.rendered)
    }

    func runtime(_ runtime: ExtensionRuntime, session id: String, didFail message: String) {
        guard let session = active, session.id == id else { return }
        fail(session, message)
    }

    /// Kept on the session too, so a wait that finds the frame already settled still sees it.
    private func fail(_ session: Session, _ message: String) {
        if session.failure == nil { session.failure = message }
        session.sink.yield(.failed(message))
    }

    func runtime(_ runtime: ExtensionRuntime, session id: String, navigationDepth: Int) {}

    func runtime(_ runtime: ExtensionRuntime, session id: String, didFinish: Void) {
        guard let session = active, session.id == id else { return }
        session.sink.yield(.finished)
    }

    func runtime(_ runtime: ExtensionRuntime, log level: String, message: String) {
        if level == "error" {
            Logger(subsystem: "com.tinycast", category: "extension-widget").error(
                "\(message, privacy: .public)")
        }
    }
}

extension ExtensionWidgetActions {
    /// The handler a click on this activation runs, if the render offered one.
    func handler(for activation: ExtensionWidgetManager.Activation) -> String? {
        switch activation {
        case .card: card
        case .item(let id): items[id]
        case .togglePlayback: togglePlayback
        case .next: next
        case .previous: previous
        }
    }
}
