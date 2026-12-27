import SwiftUI

/// One manifest widget on its extension's settings page, with the launcher row's Add or Remove.
struct ExtensionWidgetRow: View {
    let installed: InstalledExtension
    let widget: ExtensionWidget
    @Environment(RaycastExtensionLibrary.self) private var library

    private var source: WidgetSource {
        .extensionWidget(
            extensionName: installed.manifest.name, widgetName: widget.name)
    }

    private var isInRow: Bool { library.widgetRow.contains(source) }
    private var isFull: Bool { library.widgetRow.count >= WidgetRowLayout.maximumWidgets }

    var body: some View {
        GridRow(alignment: .center) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                HStack(spacing: Theme.Spacing.sm) {
                    Text(widget.title)
                    Text(String(localized: "Widget"))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, Theme.Spacing.xs)
                        .padding(.vertical, 1)
                        .background(Theme.Colors.controlSurface, in: .capsule)
                }
                if !widget.description.isEmpty {
                    Text(widget.description)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .gridColumnAlignment(.leading)
            control
                .frame(width: Self.controlWidth, alignment: .trailing)
                .gridColumnAlignment(.trailing)
        }
        .padding(.vertical, Theme.Spacing.xxs)
    }

    @ViewBuilder
    private var control: some View {
        Button(isInRow ? "Remove from Row" : "Add to Row", action: toggle)
            .disabled(!isInRow && isFull)
            .help(addHint)
    }

    private var addHint: String {
        isInRow || !isFull ? "" : String(localized: "The row holds four widgets already.")
    }

    private func toggle() {
        library.setInWidgetRow(source, isInRow: !isInRow)
    }

    private static var controlWidth: CGFloat { 160 }
}
