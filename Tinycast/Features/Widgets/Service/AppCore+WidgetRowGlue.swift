import Foundation
import Observation

/// tinycast-rosebled: this fork's widget row in place of upstream's. Upstream's widget engine stays
/// inert, with its own layout kept empty so its strip and keys never activate, while its services
/// (clock zones, flights, plan usage, chats, system samplers) feed the row's cards.
extension AppCore {
    func startWidgetRowGlue() {
        clearUpstreamWidgetLayout()
        watchWidgetRow({ $0.settings.widgetLayout.slots.isEmpty }) { core, _, _ in
            core.clearUpstreamWidgetLayout()
        }
        // Plan usage keeps its providers tracked while the row holds AI Usage, as upstream's layout does.
        watchWidgetRow({ core in RowContents(core.widgetRow) }) { core, _, _ in
            core.planUsageCoordinator.applyEnabled()
            UpstreamWidgetCards(core: core).retainPages()
        }
        synchronizeUpstreamWidgetFeed()
        watchWidgetRow({ core in core.upstreamWidgetsShown }) { core, _, _ in
            core.synchronizeUpstreamWidgetFeed()
        }
        // A fresh launcher starts on the first card again, as upstream's `PaletteState.prepare` resets
        // its selected widget: a new root screen (`resetToken`) with nothing behind it.
        watchWidgetRow({ core in LauncherReset(core.palette) }) { core, old, new in
            if new.token != old.token, new.isLauncherRoot { core.widgetRow.keyboardCard = nil }
        }
        // The selection follows its card when the row is reordered, or hands over when it leaves.
        watchWidgetRow({ core in
            WidgetStrip.shown(core.widgetRow.placements, extensionsEnabled: core.raycastExtensions.manager.isEnabled).map(\.id)
        }) { core, old, new in
            let row = core.widgetRow
            guard core.palette.selection == 0 && WidgetStrip.shows(core) || row.keyboardCard != nil else { return }
            let (card, index) = WidgetRowKeyboard.card(after: old, in: new, selected: row.keyboardCard)
            row.keyboardCard = card
            row.keyboardIndex = index
        }
    }

    /// Upstream's own cards would draw its strip and claim its keys; the row draws them instead.
    private func clearUpstreamWidgetLayout() {
        guard !settings.widgetLayout.slots.isEmpty else { return }
        var layout = settings.widgetLayout
        for slot in layout.slots { layout.remove(slot.kind) }
        settings.widgetLayout = layout
    }

    // MARK: - Upstream's sources

    /// The upstream cards on screen: the row's while a visible palette shows it, every one while
    /// the manager's gallery is open.
    private var upstreamWidgetsShown: Set<LauncherWidget> {
        let isVisible = palette.isVisible && WidgetStrip.shows(self) || widgetManager.isOpen
        guard isVisible else { return [] }
        let shown =
            widgetManager.isOpen
            ? BuiltInWidget.allCases : widgetRow.placements.compactMap(\.source.builtInWidget)
        return Set(shown.compactMap(\.launcherWidget))
    }

    private func synchronizeUpstreamWidgetFeed() {
        widgetFeed.upstream.setActive(upstreamWidgetsShown, widgets: widgets)
    }

    private struct LauncherReset: Equatable {
        let token: UUID
        let isLauncherRoot: Bool

        @MainActor init(_ palette: PaletteState) {
            token = palette.resetToken
            isLauncherRoot = palette.mode == .launcher && !palette.canGoBack
        }
    }

    private struct RowContents: Equatable {
        let placements: [WidgetPlacement]
        let isHidden: Bool

        @MainActor init(_ row: WidgetRowStore) {
            placements = row.placements
            isHidden = row.isHidden
        }
    }

    // MARK: -

    /// Calls `changed` with the old and new value each time `read` changes, as `track` does.
    @discardableResult
    private func watchWidgetRow<Value: Equatable>(
        _ read: @escaping @Sendable @MainActor (AppCore) -> Value,
        changed: @escaping @Sendable @MainActor (AppCore, _ old: Value, _ new: Value) -> Void
    ) -> Value {
        let box = WidgetRowWatch<Value>()
        let value = withObservationTracking { read(self) } onChange: { [weak self] in
            Task { @MainActor in
                guard let self, let old = box.value else { return }
                let new = self.watchWidgetRow(read, changed: changed)
                if new != old { changed(self, old, new) }
            }
        }
        box.value = value
        return value
    }
}

@MainActor
private final class WidgetRowWatch<Value> {
    var value: Value?
}
