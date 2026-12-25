import Synchronization

/// HTTPClient được tạo trước SessionStore → chuyển tiếp 401 qua hộp này.
final class UnauthorizedRelay: Sendable {
    private let handler = Mutex<(@Sendable (String) async -> Void)?>(nil)
    func set(_ handler: @escaping @Sendable (String) async -> Void) { self.handler.withLock { $0 = handler } }
    func notify(_ token: String) async { await handler.withLock { $0 }?(token) }
}
