import SwiftUI

/// What the row draws a built-in card on: the same surface and geometry as an extension's card.
struct BuiltInWidgetCard<Content: View>: View {
    let height: CGFloat
    private let onTap: (() -> Void)?
    private let content: Content

    @Environment(\.metrics) private var metrics

    init(
        height: CGFloat, onTap: (() -> Void)? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.height = height
        self.onTap = onTap
        self.content = content()
    }

    var body: some View {
        if let onTap {
            surface.onTapGesture(perform: onTap)
        } else {
            surface
        }
    }

    private var surface: some View {
        content
            .padding(metrics.scaled(BuiltInWidgetStyle.padding))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .frame(height: height)
            .background { background }
            .clipShape(shape)
            .contentShape(shape)
    }

    private var shape: some InsettableShape {
        RoundedRectangle(
            cornerRadius: metrics.scaled(BuiltInWidgetStyle.radius), style: .continuous)
    }

    private var background: some View {
        // Glass past the card on every side, so its own rim is clipped away and the hairline is the edge.
        Color.clear.glassEffect(SpaceTheme.tinted(.regular), in: Rectangle())
            .padding(-metrics.scaled(BuiltInWidgetStyle.glassBleed))
            .clipShape(shape)
            .overlay { shape.strokeBorder(BuiltInWidgetStyle.rim, lineWidth: BuiltInWidgetStyle.rimWidth) }
    }
}
