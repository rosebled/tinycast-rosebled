import Foundation

/// What the manager drags as text: a card already in the row, or a widget from the gallery.
enum WidgetDragPayload: Equatable {
    case placement(UUID)
    case widget(WidgetSource)

    private static let placementPrefix = "tinycast-widget-placement:"
    private static let widgetPrefix = "tinycast-widget:"

    var string: String {
        switch self {
        case .placement(let id):
            return Self.placementPrefix + id.uuidString
        case .widget(let source):
            let json = (try? JSONEncoder().encode(source)).flatMap { String(data: $0, encoding: .utf8) }
            return Self.widgetPrefix + (json ?? "")
        }
    }

    init?(_ string: String) {
        if string.hasPrefix(Self.placementPrefix),
            let id = UUID(uuidString: String(string.dropFirst(Self.placementPrefix.count))) {
            self = .placement(id)
        } else if string.hasPrefix(Self.widgetPrefix),
            let source = try? JSONDecoder().decode(
                WidgetSource.self, from: Data(string.dropFirst(Self.widgetPrefix.count).utf8)) {
            self = .widget(source)
        } else {
            return nil
        }
    }
}
