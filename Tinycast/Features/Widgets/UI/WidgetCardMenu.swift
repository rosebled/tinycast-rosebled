import AppKit
import SwiftUI

/// One line of a card's right-click menu; a nil action is a separator.
struct WidgetCardMenuItem {
    var title = ""
    var isEnabled = true
    /// What ⌘K's menu draws beside it and the chord it names; the right-click menu shows neither.
    var symbol: String?
    var shortcut: String?
    var action: (@MainActor @Sendable () -> Void)?

    static var separator: WidgetCardMenuItem { WidgetCardMenuItem() }
}

extension View {
    /// Raycast's host-owned card menu: the items are read at the click, so they match the row then.
    func widgetCardMenu(_ items: @escaping () -> [WidgetCardMenuItem]) -> some View {
        overlay(WidgetCardMenuCatcher(items: items))
    }
}

/// Claims only right-mouse events, like `RightClickCatcher`, and pops a native menu at the click.
private struct WidgetCardMenuCatcher: NSViewRepresentable {
    let items: () -> [WidgetCardMenuItem]

    func makeNSView(context: Context) -> NSView { CatcherView(items: items) }
    func updateNSView(_ nsView: NSView, context: Context) {
        (nsView as? CatcherView)?.items = items
    }

    private final class CatcherView: NSView {
        var items: () -> [WidgetCardMenuItem]
        /// The open menu's actions, kept alive until it closes.
        private var actions: [@MainActor @Sendable () -> Void] = []

        init(items: @escaping () -> [WidgetCardMenuItem]) {
            self.items = items
            super.init(frame: .zero)
        }
        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError() }

        override func rightMouseDown(with event: NSEvent) {
            let menu = NSMenu()
            menu.autoenablesItems = false
            actions = []
            for item in items() {
                guard let action = item.action else {
                    if menu.items.last.map({ !$0.isSeparatorItem }) ?? false {
                        menu.addItem(.separator())
                    }
                    continue
                }
                let entry = NSMenuItem(
                    title: item.title, action: #selector(run(_:)), keyEquivalent: "")
                entry.target = self
                entry.tag = actions.count
                entry.isEnabled = item.isEnabled
                actions.append(action)
                menu.addItem(entry)
            }
            NSMenu.popUpContextMenu(menu, with: event, for: self)
        }

        @objc private func run(_ sender: NSMenuItem) {
            guard actions.indices.contains(sender.tag) else { return }
            // After the menu has closed, so a pane it opens is not fighting the menu's tracking.
            let action = actions[sender.tag]
            Task { @MainActor in action() }
        }

        override func hitTest(_ point: NSPoint) -> NSView? {
            switch NSApp.currentEvent?.type {
            case .rightMouseDown, .rightMouseUp, .rightMouseDragged:
                return super.hitTest(point)
            default:
                return nil
            }
        }
    }
}
