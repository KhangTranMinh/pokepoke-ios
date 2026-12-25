import Synchronization

/// Như `UnauthorizedRelay`: chuyển tiếp `403 feature_disabled` từ HTTPClient sang `FeatureFlagsStore`.
final class FeatureDisabledRelay: Sendable {
    private let handler = Mutex<(@Sendable (String?) async -> Void)?>(nil)
    func set(_ handler: @escaping @Sendable (String?) async -> Void) { self.handler.withLock { $0 = handler } }
    func notify(_ key: String?) async { await handler.withLock { $0 }?(key) }
}
