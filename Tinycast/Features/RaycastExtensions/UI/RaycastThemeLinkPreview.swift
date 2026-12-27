import AppKit
import SwiftUI

/// tinycast-space: previews a highlighted row's `raycast://theme` link on the palette while it is up.
struct RaycastThemeLinkPreview: ViewModifier {
    let screen: RaycastExtensionScreen
    let selection: Int

    func body(content: Content) -> some View {
        content
            .onChange(of: target(at: selection), initial: true) { _, target in
                SpaceTheme.preview(target, in: NSApp.keyWindow)
            }
            .onDisappear { SpaceTheme.preview(nil, in: nil) }
    }

    private func target(at index: Int) -> RaycastThemeLink.Target? {
        screen.actionPanel(forItemAt: index).flatMap(Self.themeLink)?.target
    }

    private static func themeLink(in node: RenderNode) -> RaycastThemeLink? {
        if let target = node.props["target"]?.stringValue, let url = URL(string: target),
            let link = RaycastThemeLink(url: url)
        {
            return link
        }
        return node.children.lazy.compactMap(themeLink).first
    }
}
