import Foundation
import Synchronization

/// Như `UnauthorizedRelay`: chuyển tiếp `426 update_required` từ HTTPClient sang `AppUpdateStore`.
final class UpdateRequiredRelay: Sendable {
    private let handler = Mutex<(@Sendable (URL?) async -> Void)?>(nil)
    func set(_ handler: @escaping @Sendable (URL?) async -> Void) { self.handler.withLock { $0 = handler } }
    func notify(_ updateURL: URL?) async { await handler.withLock { $0 }?(updateURL) }
}
