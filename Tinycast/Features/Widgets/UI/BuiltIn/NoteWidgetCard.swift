import SwiftUI

/// The note card: the open note's title and its first plain lines.
struct NoteWidgetCard: View {
    let height: CGFloat

    @Environment(AppCore.self) private var core
    @Environment(AppSettings.self) private var settings
    @Environment(NotesStore.self) private var notes
    @Environment(\.metrics) private var metrics

    var body: some View {
        BuiltInWidgetCard(height: height, onTap: open) {
            content
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(BuiltInWidget.note.title)
    }

    @ViewBuilder
    private var content: some View {
        if !settings.notesEnabled {
            BuiltInWidgetMessage(title: BuiltInWidget.note.title, message: "Notes are off")
        } else {
            preview
        }
    }

    private var preview: some View {
        let title = notes.activeTitle
        let lines = NotePreview.make(
            source: notes.source, title: title, limit: NotePreview.limit
        ).lines
        return VStack(alignment: .leading, spacing: metrics.scaled(BuiltInWidgetStyle.headerGap)) {
            Text(title)
                .font(.system(size: metrics.scaled(BuiltInWidgetStyle.title), weight: .semibold))
                .foregroundStyle(Theme.Colors.textPrimary)
                .lineLimit(1)
            ForEach(lines) { line in
                Text(line.text)
                    .font(.system(size: metrics.scaled(BuiltInWidgetStyle.caption)))
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
    }

    private func open() {
        guard settings.notesEnabled else {
            core.settingsCoordinator.showSettings(tab: .notes)
            return
        }
        core.notesCoordinator.show()
    }
}
