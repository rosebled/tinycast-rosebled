import Foundation

/// The launcher's widget row: its cards, their sizes and whether it shows; never in a backup.
@MainActor
@Observable
final class WidgetRowStore {
    private struct Contents: Codable {
        var placements: [WidgetPlacement] = []
        var isHidden = false

        init() {}

        /// Each key decodes on its own, so a new field cannot take the whole row down with it.
        init(from decoder: Decoder) throws {
            let record = try decoder.container(keyedBy: CodingKeys.self)
            placements = try record.decodeIfPresent(
                [WidgetPlacement].self, forKey: .placements) ?? []
            isHidden = try record.decodeIfPresent(Bool.self, forKey: .isHidden) ?? false
        }
    }

    @ObservationIgnored private let fileURL: URL
    @ObservationIgnored private var isDirty = false
    @ObservationIgnored private var flushTask: Task<Void, Never>?

    private var contents: Contents

    var placements: [WidgetPlacement] { contents.placements }
    /// "Hide All Widgets": the row keeps its cards and stops drawing, and running, them.
    var isHidden: Bool { contents.isHidden }

    init(fileURL: URL = AppPaths.applicationSupport().appending(path: "widget-row.json")) {
        self.fileURL = fileURL
        try? FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        contents =
            (try? Data(contentsOf: fileURL))
            .flatMap { try? JSONDecoder().decode(Contents.self, from: $0) }
            ?? Contents()
        if contents.placements.count > WidgetRowLayout.maximumWidgets {
            contents.placements = Array(contents.placements.prefix(WidgetRowLayout.maximumWidgets))
        }
        refill()
    }

    // MARK: - The row

    /// Appends a card and refills the row; nil once the row holds four, or already holds it.
    @discardableResult
    func add(_ source: WidgetSource) -> WidgetPlacement? {
        guard contents.placements.count < WidgetRowLayout.maximumWidgets,
            !contents.placements.contains(where: { $0.source == source })
        else { return nil }
        contents.placements.append(WidgetPlacement(source: source))
        refill()
        scheduleFlush()
        return contents.placements.last
    }

    func remove(_ id: UUID) {
        remove(ids: [id])
    }

    /// An extension's uninstall or a dropped widget: the manager names the cards the row loses.
    func remove(ids someIDs: Set<UUID>) {
        guard contents.placements.contains(where: { someIDs.contains($0.id) }) else { return }
        contents.placements.removeAll { someIDs.contains($0.id) }
        refill()
        scheduleFlush()
    }

    func move(_ id: UUID, by delta: Int) {
        guard let index = contents.placements.firstIndex(where: { $0.id == id }),
            contents.placements.indices.contains(index + delta)
        else { return }
        let placement = contents.placements.remove(at: index)
        contents.placements.insert(placement, at: index + delta)
        scheduleFlush()
    }

    func larger(_ id: UUID) {
        resize(id) { WidgetRowLayout.larger($0, index: $1) }
    }

    func smaller(_ id: UUID) {
        resize(id) { WidgetRowLayout.smaller($0, index: $1) }
    }

    func setHidden(_ isHidden: Bool) {
        guard isHidden != contents.isHidden else { return }
        contents.isHidden = isHidden
        scheduleFlush()
    }

    // MARK: - Persistence

    func flush() {
        flushTask?.cancel()
        flushTask = nil
        guard isDirty, let data = try? JSONEncoder().encode(contents) else { return }
        isDirty = false
        try? data.write(to: fileURL, options: .atomic)
    }

    /// A row that no longer fills twelve columns takes an equal split, as adding a card does.
    private func refill() {
        let spans = WidgetRowLayout.normalised(contents.placements.map(\.span))
        guard spans.count == contents.placements.count else { return }
        for index in contents.placements.indices { contents.placements[index].span = spans[index] }
    }

    /// Writes a row the layout allows; anything else becomes an equal split.
    private func resize(_ id: UUID, _ arrangement: ([Int], Int) -> [Int]?) {
        guard let index = contents.placements.firstIndex(where: { $0.id == id }) else { return }
        let spans = contents.placements.map(\.span)
        guard let resized = arrangement(spans, index), resized.count == spans.count,
            resized != spans
        else { return }
        for position in contents.placements.indices {
            contents.placements[position].span = resized[position]
        }
        scheduleFlush()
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
