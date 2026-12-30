import AppKit
import SwiftUI

/// Manage Widgets' window; while open, extension widgets outside the row run as previews.
@MainActor
@Observable
final class WidgetManagerCoordinator {
    private(set) var isOpen = false

    /// Environment injection and the row's stores; never state this type owns.
    @ObservationIgnored private unowned let core: AppCore
    /// One id per widget while open, so a preview added to the row keeps its frame.
    @ObservationIgnored private var previewIDs: [WidgetSource: UUID] = [:]
    @ObservationIgnored private lazy var window = AppWindowController(
        title: String(localized: "Manage Widgets"), contentSize: WidgetManagerView.size(metrics: metrics),
        activation: core.activationPolicy, closesOnEscape: true,
        onClose: { [weak self] in self?.didClose() })

    init(core: AppCore) {
        self.core = core
    }

    private var metrics: InterfaceMetrics { core.settings.interfaceSize.metrics }

    /// The two root-search commands.
    func run(_ command: CommandID) {
        switch command {
        case .manageWidgets:
            show()
        case .toggleWidgetVisibility:
            core.widgetRow.setHidden(!core.widgetRow.isHidden)
        default:
            break
        }
    }

    func show() {
        if core.paletteCoordinator.isVisible { core.paletteCoordinator.hidePalette(restoreFocus: false) }
        let built = window.show { [core] in
            WidgetManagerView(onDone: { [weak self] in self?.close() })
                .paletteEnvironment(core)
        }
        guard built else { return }
        isOpen = true
    }

    func close() {
        window.close()
    }

    private func didClose() {
        isOpen = false
        previewIDs = [:]
    }

    /// Every installed extension widget, in catalog order, with the id it runs under here.
    var extensionWidgets: [(id: UUID, source: WidgetSource, owner: InstalledExtension, widget: ExtensionWidget)] {
        guard core.raycastExtensions.manager.isEnabled else { return [] }
        return core.raycastExtensions.manager.installed.flatMap { owner in
            owner.manifest.widgets.map { widget in
                let source = WidgetSource.extensionWidget(
                    extensionName: owner.manifest.name, widgetName: widget.name)
                return (previewID(for: source), source, owner, widget)
            }
        }
    }

    /// The id a widget shows under: its row card's while it is in the row, else its preview's.
    func previewID(for source: WidgetSource) -> UUID {
        if let placement = core.widgetRow.placements.first(where: { $0.source == source }) {
            previewIDs[source] = placement.id
            return placement.id
        }
        if let id = previewIDs[source] { return id }
        let id = UUID()
        previewIDs[source] = id
        return id
    }

    /// The id a card joins the row under, from anywhere: its preview's while the window is open.
    func rowID(for source: WidgetSource) -> UUID {
        isOpen ? previewID(for: source) : UUID()
    }

    /// What the extension manager runs beside the row while the window is open.
    var previewPlacements: [ExtensionWidgetManager.Placement] {
        guard isOpen else { return [] }
        let inRow = Set(core.widgetRow.placements.map(\.source))
        return extensionWidgets.compactMap { entry in
            guard !inRow.contains(entry.source), let names = entry.source.extensionWidget else { return nil }
            return ExtensionWidgetManager.Placement(
                id: entry.id, extensionName: names.extensionName, widgetName: names.widgetName)
        }
    }

    /// A gallery drop or menu: joins the row at `position` (the end when nil), unless it is full.
    /// Only a widget the gallery offers: dragged text from elsewhere can name one that isn't installed.
    @discardableResult
    func add(_ source: WidgetSource, at position: Int? = nil) -> Bool {
        guard source.builtInWidget != nil || extensionWidgets.contains(where: { $0.source == source })
        else { return false }
        return core.widgetRow.add(source, id: previewID(for: source), at: position) != nil
    }

    func remove(_ source: WidgetSource) {
        guard let placement = core.widgetRow.placements.first(where: { $0.source == source }) else { return }
        core.widgetRow.remove(placement.id)
    }
}
