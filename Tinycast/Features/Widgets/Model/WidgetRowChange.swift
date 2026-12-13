import Foundation

/// One edit to the launcher's widget row, asked of the main app by its card menu or Settings.
enum WidgetRowChange: Codable, Sendable, Equatable {
    case move(UUID, by: Int)
    case resize(UUID, span: Int)
    case remove(UUID)
    case setHidden(Bool)
}
