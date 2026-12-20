import Foundation

/// One card in the launcher's widget row: what it shows and how many columns it takes.
struct WidgetPlacement: Codable, Sendable, Hashable, Identifiable {
    let id: UUID
    var source: WidgetSource
    /// Columns out of twelve; `WidgetRowLayout` owns which combinations fill the row.
    var span: Int

    init(id: UUID = UUID(), source: WidgetSource, span: Int = WidgetRowLayout.columns) {
        self.id = id
        self.source = source
        self.span = span
    }
}

/// Where a card's content comes from: one of Tinycast's own cards, or one an extension supplies.
enum WidgetSource: Codable, Sendable, Hashable {
    case builtIn(BuiltInWidget)
    case extensionWidget(extensionName: String, widgetName: String)

    /// The manifest widget behind this card, for the extension manager; nil for a built-in.
    var extensionWidget: (extensionName: String, widgetName: String)? {
        switch self {
        case .builtIn: nil
        case .extensionWidget(let extensionName, let widgetName): (extensionName, widgetName)
        }
    }

    /// The built-in card behind this source; nil for an extension widget.
    var builtInWidget: BuiltInWidget? {
        switch self {
        case .builtIn(let widget): widget
        case .extensionWidget: nil
        }
    }
}
