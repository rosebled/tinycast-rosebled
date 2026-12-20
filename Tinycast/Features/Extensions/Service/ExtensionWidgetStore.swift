import Foundation

/// Each card's last frame, keyed by its row placement; kept out of extension storage and backups.
@MainActor
@Observable
final class ExtensionWidgetStore {
    private struct Contents: Codable {
        /// Keyed by the placement's id string, so the JSON stays a plain object.
        var snapshots: [String: ExtensionWidgetSnapshot] = [:]

        init() {}

        /// Each key decodes on its own, so a new field cannot take every frame down with it.
        init(from decoder: Decoder) throws {
            let record = try decoder.container(keyedBy: CodingKeys.self)
            snapshots = try record.decodeIfPresent(
                [String: ExtensionWidgetSnapshot].self, forKey: .snapshots) ?? [:]
        }
    }

    @ObservationIgnored private let fileURL: URL
    @ObservationIgnored private var isDirty = false
    @ObservationIgnored private var flushTask: Task<Void, Never>?

    private var contents: Contents

    init(fileURL: URL = AppPaths.applicationSupport().appending(path: "extension-widgets.json")) {
        self.fileURL = fileURL
        try? FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        contents =
            (try? Data(contentsOf: fileURL))
            .flatMap { try? JSONDecoder().decode(Contents.self, from: $0) }
            ?? Contents()
    }

    func snapshot(for id: UUID) -> ExtensionWidgetSnapshot? {
        contents.snapshots[id.uuidString]
    }

    /// A failure keeps the last frame and its age, and backs off; a success replaces both.
    func record(
        content: ExtensionWidgetContent?, error: String?, digest: String, now: Date, for id: UUID
    ) {
        let previous = contents.snapshots[id.uuidString]
        contents.snapshots[id.uuidString] = ExtensionWidgetSnapshot(
            content: error == nil ? content : (content ?? previous?.content), error: error,
            updatedAt: error == nil ? now : (previous?.updatedAt ?? now), digest: digest, lastRun: now,
            consecutiveFailures: error == nil ? 0 : (previous?.consecutiveFailures ?? 0) + 1)
        scheduleFlush()
    }

    /// An extension update never draws the old build's frame, and a card out of the row keeps none.
    func retainSnapshots(matching digests: [UUID: String]) {
        let stale = contents.snapshots.filter { key, snapshot in
            guard let id = UUID(uuidString: key) else { return true }
            return digests[id] != snapshot.digest
        }
        guard !stale.isEmpty else { return }
        for key in stale.keys { contents.snapshots[key] = nil }
        scheduleFlush()
    }

    /// A card the row dropped: its frame goes with it, so re-adding one starts clean.
    func remove(ids: Set<UUID>) {
        guard ids.contains(where: { contents.snapshots[$0.uuidString] != nil }) else { return }
        for id in ids { contents.snapshots[id.uuidString] = nil }
        scheduleFlush()
    }

    func flush() {
        flushTask?.cancel()
        flushTask = nil
        guard isDirty, let data = try? JSONEncoder().encode(contents) else { return }
        isDirty = false
        try? data.write(to: fileURL, options: .atomic)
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
