import Synchronization

/// `sleep` giả cho vòng hỏi lại: mỗi `tick()` cho chạy đúng một lượt.
public final class ManualSleeper: Sendable {
    private struct State {
        var waiters: [(id: Int, continuation: CheckedContinuation<Void, any Error>)] = []
        var cancelled: Set<Int> = []
        var nextId = 0
        var durations: [Duration] = []
    }
    private let state = Mutex(State())

    public init() {}

    public var durations: [Duration] { state.withLock { $0.durations } }
    /// Đang có vòng nào chờ lượt tiếp.
    public var isWaiting: Bool { state.withLock { !$0.waiters.isEmpty } }

    public func sleep(_ duration: Duration) async throws {
        let id = state.withLock { state in
            state.nextId += 1
            state.durations.append(duration)
            return state.nextId
        }
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
                let isCancelled = state.withLock { state in
                    if state.cancelled.contains(id) { return true }
                    state.waiters.append((id, continuation))
                    return false
                }
                if isCancelled { continuation.resume(throwing: CancellationError()) }
            }
        } onCancel: {
            let waiter = state.withLock { state -> CheckedContinuation<Void, any Error>? in
                state.cancelled.insert(id)
                guard let index = state.waiters.firstIndex(where: { $0.id == id }) else { return nil }
                return state.waiters.remove(at: index).continuation
            }
            waiter?.resume(throwing: CancellationError())
        }
    }

    public func tick() {
        let waiters = state.withLock { state in
            defer { state.waiters = [] }
            return state.waiters
        }
        for waiter in waiters { waiter.continuation.resume() }
    }
}
