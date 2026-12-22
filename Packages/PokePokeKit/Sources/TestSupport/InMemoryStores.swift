import Core
import Foundation
import Synchronization

/// Store giả trong bộ nhớ cho test (I18.4: tách khỏi `Core`).
public final class InMemoryKeyValueStore: KeyValueStore {
    private let storage: Mutex<[String: String]>
    public init(_ initial: [String: String] = [:]) { storage = Mutex(initial) }
    public func string(_ key: String) -> String? { storage.withLock { $0[key] } }
    public func set(_ value: String?, _ key: String) { storage.withLock { $0[key] = value } }
}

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
