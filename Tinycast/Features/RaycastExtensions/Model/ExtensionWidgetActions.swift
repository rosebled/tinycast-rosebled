import Foundation

/// One render's handler ids: session-scoped, so never persisted with the content.
struct ExtensionWidgetActions: Sendable, Equatable {
    /// The card's primary action, and each item's, keyed by the item's id.
    var card: String?
    var items: [String: String] = [:]
    var togglePlayback: String?
    var next: String?
    var previous: String?

    /// Push, form and picker actions need a surface a card lacks, so they are refused, not dropped.
    init(node: RenderNode) throws {
        card = try Self.primary(in: node.node("actions"))
        if node.type == "Widget.Media" {
            togglePlayback = node.handler("onTogglePlayback")
            next = node.handler("onNext")
            previous = node.handler("onPrevious")
        }
        for item in node.children where item.type.hasSuffix(".Item") {
            guard let id = item.string("id"),
                let handler = try Self.primary(in: item.node("actions"))
            else { continue }
            items[id] = handler
        }
    }

    /// A submenu is left alone: a card has no menu to open it from.
    private static func primary(in panel: RenderNode?) throws -> String? {
        guard let panel else { return nil }
        var handlers: [String] = []
        func walk(_ node: RenderNode) throws {
            for child in node.children {
                switch child.type {
                case "Action":
                    guard child.bool("nonCallback") != true else {
                        throw ValidationError.notACallback
                    }
                    if let handler = child.handler("onAction") { handlers.append(handler) }
                case "ActionPanel.Section":
                    try walk(child)
                default:
                    continue
                }
            }
        }
        try walk(panel)
        return handlers.first
    }

    enum ValidationError: LocalizedError, Equatable {
        case notACallback

        var errorDescription: String? {
            String(localized: "Widgets support callback actions only.")
        }
    }
}
