import SwiftUI

/// The built-in cards' own geometry and ink; nothing here is shared with an extension's card.
enum BuiltInWidgetStyle {
    static let padding: CGFloat = 10
    /// Concentric with the panel's 26 across the strip's 8-point inset.
    static let radius: CGFloat = 18
    static let headerGap: CGFloat = 2
    static let rowGap: CGFloat = 2
    static let artwork: CGFloat = 44
    /// Concentric with the card, so the artwork's corner nests in the card's as Raycast's does.
    static let artworkRadius: CGFloat = radius - padding
    static let sourceBadge: CGFloat = 12
    /// The clear margin a macOS app icon keeps around its drawn shape, as a share of its side.
    static let iconMargin: CGFloat = 0.1
    static let mediaButton: CGFloat = 22
    static let mediaControl: CGFloat = 18

    static let title: CGFloat = 11
    static let caption: CGFloat = 11
    static let detail: CGFloat = 10
    static let hero: CGFloat = 22
    static let hour: CGFloat = 9
    /// Wide enough for "12 AM" at the hour size, so every column lines up.
    static let hourColumn: CGFloat = 30
    static let pageDot: CGFloat = 4
    static let pageDotGap: CGFloat = 3

    /// The hairline macOS draws round the palette's window, traced round each card as well.
    static var rim: Color { Theme.Colors.ramp(dark: 0.12, light: 0.5) }
    static let rimWidth: CGFloat = 1
    static let glassBleed: CGFloat = 4
    static var tile: Color { Theme.Colors.ramp(dark: 0.045, light: 0.035) }
    /// The play button is white on the dark card, so its light branch inverts to stay visible.
    static var buttonFill: Color {
        Theme.Colors.adaptive(dark: .srgbInk(1, alpha: 1), light: .srgbInk(0.12, alpha: 1))
    }
    static var buttonInk: Color {
        Theme.Colors.adaptive(dark: .srgbInk(0, alpha: 0.9), light: .srgbInk(1, alpha: 1))
    }
}
