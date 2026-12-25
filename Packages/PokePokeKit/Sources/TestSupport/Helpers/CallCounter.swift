import Synchronization

/// Đếm số lần gọi, dùng được trong closure `@Sendable`.
/// Đặt ở TestSupport (không MainActor). Nếu khai báo class này trong test target có defaultIsolation(MainActor),
/// closure @Sendable sẽ báo "main actor-isolated ... cannot be called from outside of the actor".
public final class CallCounter: Sendable {
    private let count = Mutex(0)
    public init() {}
    public var value: Int { count.withLock { $0 } }
    public func increment() { count.withLock { $0 += 1 } }
}
