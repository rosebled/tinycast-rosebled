import SwiftUI

/// A built-in card with nothing to show yet, or a feature that has to be switched on first.
struct BuiltInWidgetMessage: View {
    let title: String
    let message: LocalizedStringResource

    @Environment(\.metrics) private var metrics

    var body: some View {
        VStack(alignment: .leading, spacing: metrics.scaled(BuiltInWidgetStyle.headerGap)) {
            Text(title)
                .font(
                    .system(
                        size: metrics.scaled(BuiltInWidgetStyle.caption), weight: .semibold)
                )
                .foregroundStyle(Theme.Colors.textSecondary)
                .lineLimit(1)
            Text(message.resolved())
                .font(.system(size: metrics.scaled(BuiltInWidgetStyle.caption)))
                .foregroundStyle(Theme.Colors.textTertiary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}
