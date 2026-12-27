import Foundation

/// One card the user added: which extension's widget, where it sits and how wide it is.
struct ExtensionWidgetPlacement: Codable, Sendable, Equatable, Identifiable {
    var id: UUID
    var extensionName: String
    var widgetName: String
    /// Columns out of twelve; `ExtensionWidgetLayout` owns which combinations fill the row.
    var span: Int

    init(id: UUID = UUID(), extensionName: String, widgetName: String, span: Int = 12) {
        self.id = id
        self.extensionName = extensionName
        self.widgetName = widgetName
        self.span = span
    }
}
