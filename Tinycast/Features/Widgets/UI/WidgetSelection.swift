import SwiftUI

extension View {
    /// The keyboard's selected card: the row's selection fill over the card and a brighter rim.
    func widgetSelection(_ isSelected: Bool) -> some View {
        modifier(WidgetSelection(isSelected: isSelected))
    }
}

private struct WidgetSelection: ViewModifier {
    let isSelected: Bool
    @Environment(\.metrics) private var metrics

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(
            cornerRadius: metrics.scaled(BuiltInWidgetStyle.radius), style: .continuous)
        content
            .overlay {
                if isSelected {
                    shape.fill(Theme.Colors.selection)
                        .overlay { shape.strokeBorder(Theme.Colors.emojiHoverBorder, lineWidth: 1.5) }
                        .allowsHitTesting(false)
                }
            }
            .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
