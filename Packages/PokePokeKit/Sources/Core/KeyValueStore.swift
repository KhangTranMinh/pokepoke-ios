import Foundation
import Synchronization

// MARK: - Key-value (UserDefaults). Chỉ lưu chuỗi: Bool → "true"/"false", số → String(n).

public protocol KeyValueStore: Sendable {
    func string(_ key: String) -> String?
    func set(_ value: String?, _ key: String)     // nil = xóa
}

public struct UserDefaultsStore: KeyValueStore {
    // UserDefaults an toàn đa luồng nhưng không khai báo Sendable → giữ suite name, lấy lại mỗi lần.
    private let suiteName: String?
    public init(suiteName: String? = nil) { self.suiteName = suiteName }
    private var defaults: UserDefaults { suiteName.flatMap(UserDefaults.init(suiteName:)) ?? .standard }
    public func string(_ key: String) -> String? { defaults.string(forKey: key) }
    public func set(_ value: String?, _ key: String) {
        if let value { defaults.set(value, forKey: key) } else { defaults.removeObject(forKey: key) }
    }
}

public final class InMemoryKeyValueStore: KeyValueStore {
    private let storage: Mutex<[String: String]>
    public init(_ initial: [String: String] = [:]) { storage = Mutex(initial) }
    public func string(_ key: String) -> String? { storage.withLock { $0[key] } }
    public func set(_ value: String?, _ key: String) { storage.withLock { $0[key] = value } }
}
