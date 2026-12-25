import Storage
import Synchronization

public final class InMemorySecureStore: SecureStore {
    private let storage = Mutex<[String: String]>([:])
    /// Khác nil → mọi hàm throw lỗi này (test nhánh lỗi).
    private let failure = Mutex<KeychainError?>(nil)
    public init() {}
    public func fail(with error: KeychainError?) { failure.withLock { $0 = error } }
    private func check() throws { if let e = failure.withLock({ $0 }) { throw e } }
    public func string(_ key: String) throws -> String? { try check(); return storage.withLock { $0[key] } }
    public func set(_ value: String?, _ key: String) throws { try check(); storage.withLock { $0[key] = value } }
    public func removeAll() throws { try check(); storage.withLock { $0.removeAll() } }
}
