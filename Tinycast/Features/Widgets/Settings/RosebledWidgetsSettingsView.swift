import SwiftUI

/// Settings › Widgets; the row is arranged in the main app's manager, which has the live cards.
struct RosebledWidgetsSettingsView: View {
    @Environment(MainAppLink.self) private var mainApp
    @AppStorage(NowPlayingSourceChoice.key) private var nowPlayingSource = NowPlayingSourceChoice.automatic

    private var status: MainAppStatus.RaycastExtensions { mainApp.status.raycastExtensions }

    var body: some View {
        Form {
            Section {
                Toggle(isOn: showsWidgets) {
                    Text("Show Widgets")
                    Text("Display widgets in root search. Turning this off keeps your widgets and layout saved.")
                }
                LabeledContent {
                    Button("Manage") { mainApp.send(.showWidgetManager) }
                } label: {
                    Text("Manage Widgets")
                    Text("Add, arrange and resize widgets.")
                }
            }
            Section("Now Playing") {
                Picker("Source", selection: $nowPlayingSource) {
                    ForEach(NowPlayingSourceChoice.allCases) { Text($0.title).tag($0) }
                }
            }
            FeatureCommandsSection(owner: .widgets, anchor: .widgetsCommands)
        }
        .formStyle(.grouped)
        .settingsScrollTarget(.widgets)
    }

    private var showsWidgets: Binding<Bool> {
        Binding(
            get: { !status.widgetsHidden },
            set: { mainApp.send(.changeWidgetRow(.setHidden(!$0))) })
    }
}
