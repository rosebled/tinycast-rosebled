import SwiftUI

/// The compact palette while widgets show: one themed panel, the bar's buttons inset in its row.
struct CompactWidgetPanel: View {
    let commands: [CommandID]
    let selection: CommandID?
    let onRun: (CommandID) -> Void
    /// The window traces its outline from what it has drawn, so it must look again once this has.
    let onSettled: () -> Void

    @Environment(PaletteState.self) private var palette
    @Environment(\.metrics) private var metrics
    @AppStorage(SpaceTheme.compactKey) private var themed = true

    /// A frame or two, so the glass has drawn; nothing here animates in, unlike the capsule.
    private static let traceDelay: TimeInterval = 0.1

    /// The search row stops short of the buttons, so the field never runs under one.
    static func rowWidth(metrics: InterfaceMetrics, count: Int) -> CGFloat {
        guard count > 0 else { return metrics.size.panelWidth }
        let buttons = CGFloat(count) * metrics.size.headerHeight
        let gaps = CGFloat(count - 1) * metrics.spacing.sm
        return metrics.size.panelWidth - buttons - gaps - metrics.size.headerPadding
    }

    /// Square glass clipped round, as the expanded panel does: rounded glass feathers its own edge.
    var body: some View {
        let tint = themed ? SpaceTheme.compactTint(selected: false) : nil
        Color.clear
            .glassEffect(.regular.tint(tint), in: Rectangle())
            .overlay { Theme.Colors.panelScrim.allowsHitTesting(false) }
            .overlay { SpaceTheme.backdrop.allowsHitTesting(false) }
            .clipShape(RoundedRectangle(cornerRadius: metrics.radius.panel, style: .continuous))
            .overlay(alignment: .topTrailing) { buttons }
            .task(id: palette.isVisible) { await settle() }
    }

    private func settle() async {
        guard palette.isVisible else { return }
        try? await Task.sleep(for: .seconds(Self.traceDelay))
        guard !Task.isCancelled else { return }
        onSettled()
    }

    private var buttons: some View {
        HStack(spacing: metrics.spacing.sm) {
            ForEach(commands, id: \.self) { button($0) }
        }
        .frame(height: metrics.size.compactHeight)
        .padding(.trailing, metrics.size.headerPadding)
    }

    private func button(_ command: CommandID) -> some View {
        let selected = selection == command
        let side = metrics.size.headerHeight
        return Button {
            onRun(command)
        } label: {
            SymbolImage(
                name: command.sfSymbol, size: metrics.scaled(Theme.Typography.headerIconSize),
                monochrome: selected
            )
            .environment(\.symbolVariants, .none)
            .foregroundStyle(selected ? selectedInk : Theme.Colors.textSecondary)
            .frame(width: side, height: side)
            .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .focusable(false)
        .help(command.name)
        .accessibilityLabel(command.name)
        .accessibilityAddTraits(selected ? [.isSelected] : [])
        .glassEffect(glass(selected: selected), in: .circle)
    }

    /// Unselected, the same inset glass as the expanded palette's floating Actions bar.
    private func glass(selected: Bool) -> Glass {
        guard selected else { return (themed ? SpaceTheme.tinted(.regular) : .regular).interactive() }
        let tint =
            (themed ? SpaceTheme.compactTint(selected: true) : nil)
            ?? Theme.Colors.compactShortcutSelectionTint
        return .regular.tint(tint).interactive()
    }

    private var selectedInk: Color {
        (themed ? SpaceTheme.compactSelectedInk : nil) ?? Theme.Colors.compactShortcutSelectedInk
    }
}
