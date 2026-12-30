import Foundation

/// The widget row and each card's last frame, kept out of extension storage and out of backups.
@MainActor
@Observable
final class ExtensionWidgetStore {
    private struct Contents: Codable {
        var placements: [ExtensionWidgetPlacement] = []
        /// Keyed by the placement's id string, so the JSON stays a plain object.
        var snapshots: [String: ExtensionWidgetSnapshot] = [:]

        init() {}

        /// Each key decodes on its own, so a new field cannot take the whole row down with it.
        init(from decoder: Decoder) throws {
            let record = try decoder.container(keyedBy: CodingKeys.self)
            placements = try record.decodeIfPresent(
                [ExtensionWidgetPlacement].self, forKey: .placements) ?? []
            snapshots = try record.decodeIfPresent(
                [String: ExtensionWidgetSnapshot].self, forKey: .snapshots) ?? [:]
        }
    }

    @ObservationIgnored private let fileURL: URL
    @ObservationIgnored private var isDirty = false
    @ObservationIgnored private var flushTask: Task<Void, Never>?

    private var contents: Contents

    var placements: [ExtensionWidgetPlacement] { contents.placements }

    init(fileURL: URL = AppPaths.applicationSupport().appending(path: "extension-widgets.json")) {
        self.fileURL = fileURL
        try? FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        contents =
            (try? Data(contentsOf: fileURL))
            .flatMap { try? JSONDecoder().decode(Contents.self, from: $0) }
            ?? Contents()
        if contents.placements.count > ExtensionWidgetLayout.maximumWidgets {
            contents.placements = Array(contents.placements.prefix(ExtensionWidgetLayout.maximumWidgets))
        }
        refill()
    }

    // MARK: - Placements

    /// Appends a card and refills the row; nil once the row holds four.
    @discardableResult
    func add(extensionName: String, widgetName: String) -> ExtensionWidgetPlacement? {
        guard contents.placements.count < ExtensionWidgetLayout.maximumWidgets else { return nil }
        let placement = ExtensionWidgetPlacement(
            extensionName: extensionName, widgetName: widgetName)
        contents.placements.append(placement)
        refill()
        scheduleFlush()
        return contents.placements.last
    }

    func remove(_ id: UUID) {
        contents.placements.removeAll { $0.id == id }
        contents.snapshots[id.uuidString] = nil
        refill()
        scheduleFlush()
    }

    func move(from index: Int, to destination: Int) {
        guard contents.placements.indices.contains(index),
            contents.placements.indices.contains(destination), index != destination
        else { return }
        let placement = contents.placements.remove(at: index)
        contents.placements.insert(placement, at: destination)
        scheduleFlush()
    }

    /// Writes a row the layout allows; anything else becomes an equal split.
    func setSpans(_ spans: [Int]) {
        guard spans.count == contents.placements.count else { return }
        let normalised = ExtensionWidgetLayout.normalised(spans)
        guard normalised != contents.placements.map(\.span) else { return }
        for index in contents.placements.indices {
            contents.placements[index].span = normalised[index]
        }
        scheduleFlush()
    }

    func removeAll(extension name: String) {
        let removed = contents.placements.filter { $0.extensionName == name }
        guard !removed.isEmpty else { return }
        contents.placements.removeAll { $0.extensionName == name }
        for placement in removed { contents.snapshots[placement.id.uuidString] = nil }
        refill()
        scheduleFlush()
    }

    // MARK: - Snapshots

    func snapshot(for id: UUID) -> ExtensionWidgetSnapshot? {
        contents.snapshots[id.uuidString]
    }

    /// A failure keeps the last frame and its age, and backs off; a success replaces both.
    func record(
        content: ExtensionWidgetContent?, error: String?, digest: String, now: Date, for id: UUID
    ) {
        guard contents.placements.contains(where: { $0.id == id }) else { return }
        let previous = contents.snapshots[id.uuidString]
        contents.snapshots[id.uuidString] = ExtensionWidgetSnapshot(
            content: error == nil ? content : (content ?? previous?.content), error: error,
            updatedAt: error == nil ? now : (previous?.updatedAt ?? now), digest: digest, lastRun: now,
            consecutiveFailures: error == nil ? 0 : (previous?.consecutiveFailures ?? 0) + 1)
        scheduleFlush()
    }

    /// An extension update never draws the old build's frame.
    func retainSnapshots(matching digests: [UUID: String]) {
        let stale = contents.snapshots.filter { id, snapshot in
            guard let placement = contents.placements.first(where: { $0.id.uuidString == id })
            else { return true }
            return digests[placement.id] != snapshot.digest
        }
        guard !stale.isEmpty else { return }
        for id in stale.keys { contents.snapshots[id] = nil }
        scheduleFlush()
    }

    func flush() {
        flushTask?.cancel()
        flushTask = nil
        guard isDirty, let data = try? JSONEncoder().encode(contents) else { return }
        isDirty = false
        try? data.write(to: fileURL, options: .atomic)
    }

    /// A row that no longer fills twelve columns takes an equal split, as adding a card does.
    private func refill() {
        let spans = ExtensionWidgetLayout.normalised(contents.placements.map(\.span))
        guard spans.count == contents.placements.count else { return }
        for index in contents.placements.indices { contents.placements[index].span = spans[index] }
    }

    private func scheduleFlush() {
        isDirty = true
        guard flushTask == nil else { return }
        flushTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(250))
            self?.flush()
        }
    }
}
