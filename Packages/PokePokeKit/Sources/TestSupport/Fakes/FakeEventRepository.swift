import AnalyticsDomain
import Synchronization
import Types

/// Hàng chờ sự kiện trong bộ nhớ. Không MainActor: protocol có hàm đồng bộ.
public final class FakeEventRepository: EventRepository {
    public struct Sent: Sendable {
        public let events: [UsageEvent]
        public let authorized: Bool
    }
    private struct State {
        var queue: [UsageEvent] = []
        var sent: [Sent] = []
        var results: [(Result<Void, AppError>, Gate?)] = []
        var disabled = false
    }
    private let state: Mutex<State>

    public init(queue: [UsageEvent] = [], sharingDisabled: Bool = false) {
        state = Mutex(State(queue: queue, disabled: sharingDisabled))
    }

    /// Kết quả lần lượt của `send` (cái cuối lặp lại); chưa đặt = thành công. `gate` giữ lần gửi "đang bay".
    public func enqueue(_ result: Result<Void, AppError>, gate: Gate? = nil) {
        state.withLock { $0.results.append((result, gate)) }
    }

    public var queue: [UsageEvent] { state.withLock { $0.queue } }
    public var sent: [Sent] { state.withLock { $0.sent } }

    public func add(_ event: UsageEvent, capacity: Int) async {
        state.withLock {
            $0.queue.append(event)
            $0.queue.removeFirst(max(0, $0.queue.count - capacity))
        }
    }
    public func pending() async -> [UsageEvent] { queue }
    public func delete(ids: [String]) async -> Bool {
        state.withLock { $0.queue.removeAll { ids.contains($0.id) } }
        return true
    }
    public func clear() async { state.withLock { $0.queue = [] } }
    public func batch(from events: [UsageEvent]) -> [UsageEvent] { Array(events.prefix(30)) }

    public func send(_ events: [UsageEvent], authorized: Bool) async throws(AppError) {
        let (result, gate) = state.withLock { state -> (Result<Void, AppError>, Gate?) in
            let index = min(state.sent.count, state.results.count - 1)
            state.sent.append(Sent(events: events, authorized: authorized))
            return index < 0 ? (.success(()), nil) : state.results[index]
        }
        await gate?.wait()
        try result.get()
    }

    public func isSharingDisabled() -> Bool { state.withLock { $0.disabled } }
    public func setSharingDisabled(_ disabled: Bool) { state.withLock { $0.disabled = disabled } }
}
