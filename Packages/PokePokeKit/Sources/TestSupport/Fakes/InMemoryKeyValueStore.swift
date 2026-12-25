import Storage
import Synchronization

/// Store giả trong bộ nhớ cho test (I18.4: tách khỏi `Core`).
public final class InMemoryKeyValueStore: KeyValueStore {
    private let storage: Mutex<[String: String]>
    public init(_ initial: [String: String] = [:]) { storage = Mutex(initial) }
    public func string(_ key: String) -> String? { storage.withLock { $0[key] } }
    public func set(_ value: String?, _ key: String) { storage.withLock { $0[key] = value } }
}
