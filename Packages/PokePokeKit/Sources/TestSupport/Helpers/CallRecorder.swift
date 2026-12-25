import Synchronization

/// Ghi lại tham số của các lần gọi.
public final class CallRecorder<Value: Sendable>: Sendable {
    private let calls = Mutex<[Value]>([])
    public init() {}
    public var values: [Value] { calls.withLock { $0 } }
    public func record(_ value: Value) { calls.withLock { $0.append(value) } }
}
