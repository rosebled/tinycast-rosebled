import Foundation

extension MainAppLink {
    /// A Raycast catalog change: the main app makes it, progress arrives on the same call.
    @discardableResult
    func call(
        _ call: RaycastExtensionCall, onEvent: @escaping (ExtensionCallEvent) -> Void = { _ in }
    ) async -> ExtensionCallResult {
        do {
            guard
                case .raycastExtensions(let result) = try await request(
                    .raycastExtensions(call), onProgress: onEvent)
            else { throw CocoaError(.coderReadCorrupt) }
            return result
        } catch is CancellationError {
            return ExtensionCallResult()
        } catch {
            return ExtensionCallResult(error: error.localizedDescription)
        }
    }
}
