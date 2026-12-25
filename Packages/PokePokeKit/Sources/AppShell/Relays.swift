import Core
import Foundation
import Networking
import Synchronization

/// HTTPClient được tạo trước SessionStore → chuyển tiếp 401 qua hộp này.
final class UnauthorizedRelay: Sendable {
    private let handler = Mutex<(@Sendable (String) async -> Void)?>(nil)
    func set(_ handler: @escaping @Sendable (String) async -> Void) { self.handler.withLock { $0 = handler } }
    func notify(_ token: String) async { await handler.withLock { $0 }?(token) }
}

/// Như `UnauthorizedRelay`: HTTPClient được tạo trước `AuthRepositoryImpl` → chuyển tiếp refresh qua hộp này.
final class TokenRefreshRelay: Sendable {
    private let handler = Mutex<(@Sendable (String) async -> TokenRefreshResult)?>(nil)
    func set(_ handler: @escaping @Sendable (String) async -> TokenRefreshResult) { self.handler.withLock { $0 = handler } }
    func refresh(_ token: String) async -> TokenRefreshResult {
        guard let handler = handler.withLock({ $0 }) else { return .loggedOut }
        return await handler(token)
    }
}

/// Như `UnauthorizedRelay`: chuyển tiếp `403 feature_disabled` từ HTTPClient sang `FeatureFlagsStore`.
final class FeatureDisabledRelay: Sendable {
    private let handler = Mutex<(@Sendable (String?) async -> Void)?>(nil)
    func set(_ handler: @escaping @Sendable (String?) async -> Void) { self.handler.withLock { $0 = handler } }
    func notify(_ key: String?) async { await handler.withLock { $0 }?(key) }
}

/// Như `UnauthorizedRelay`: chuyển tiếp `426 update_required` từ HTTPClient sang `AppUpdateStore`.
final class UpdateRequiredRelay: Sendable {
    private let handler = Mutex<(@Sendable (URL?) async -> Void)?>(nil)
    func set(_ handler: @escaping @Sendable (URL?) async -> Void) { self.handler.withLock { $0 = handler } }
    func notify(_ updateURL: URL?) async { await handler.withLock { $0 }?(updateURL) }
}
