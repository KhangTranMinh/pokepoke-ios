import Foundation
import Security
import Synchronization

// MARK: - Secure store (Keychain). Lỗi được throw → tầng Data đổi thành AppError.storage.

public protocol SecureStore: Sendable {
    func string(_ key: String) throws -> String?
    func set(_ value: String?, _ key: String) throws   // nil = xóa
    func removeAll() throws
}

public struct KeychainError: Error, Equatable, Sendable { public let status: OSStatus }

/// Generic password, một `service` cho mỗi nhóm khóa (vd. "<bundleId>.auth").
public struct KeychainStore: SecureStore {
    public let service: String
    public init(service: String) { self.service = service }

    private func query(_ key: String? = nil) -> [String: Any] {
        var q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service]
        if let key { q[kSecAttrAccount as String] = key }
        return q
    }

    public func string(_ key: String) throws -> String? {
        var q = query(key)
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        let status = SecItemCopyMatching(q as CFDictionary, &item)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = item as? Data else { throw KeychainError(status: status) }
        return String(decoding: data, as: UTF8.self)
    }

    public func set(_ value: String?, _ key: String) throws {
        let deleteStatus = SecItemDelete(query(key) as CFDictionary)
        guard deleteStatus == errSecSuccess || deleteStatus == errSecItemNotFound else {
            throw KeychainError(status: deleteStatus)
        }
        guard let value else { return }
        var add = query(key)
        add[kSecValueData as String] = Data(value.utf8)
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        let status = SecItemAdd(add as CFDictionary, nil)
        guard status == errSecSuccess else { throw KeychainError(status: status) }
    }

    public func removeAll() throws {
        let status = SecItemDelete(query() as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw KeychainError(status: status) }
    }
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
