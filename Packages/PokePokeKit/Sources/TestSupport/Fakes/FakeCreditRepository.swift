import CreditDomain
import Synchronization
import Types

/// Không MainActor: protocol có hàm đồng bộ.
public final class FakeCreditRepository: CreditRepository {
    private struct State {
        var balances: [(Result<Int, AppError>, Gate?)] = []
        var balanceCalls = 0
        var pages: [(Result<CreditPage, AppError>, Gate?)] = []
        var cursors: [String?] = []
        var saved: (userId: String, balance: Int)?
    }
    private let state: Mutex<State>

    public init(saved: (userId: String, balance: Int)? = nil) { state = Mutex(State(saved: saved)) }

    /// Kết quả lần lượt của `balance` (cái cuối lặp lại). `gate` giữ lần gọi tương ứng "đang bay".
    public func enqueueBalance(_ result: Result<Int, AppError>, gate: Gate? = nil) {
        state.withLock { $0.balances.append((result, gate)) }
    }

    /// Như `enqueueBalance`, cho `entries`.
    public func enqueuePage(_ result: Result<CreditPage, AppError>, gate: Gate? = nil) {
        state.withLock { $0.pages.append((result, gate)) }
    }

    public var balanceCalls: Int { state.withLock { $0.balanceCalls } }
    /// Cursor của từng lần gọi `entries`.
    public var cursors: [String?] { state.withLock { $0.cursors } }
    public var saved: Int? { state.withLock { $0.saved?.balance } }

    public func balance() async throws(AppError) -> Int {
        let (result, gate) = state.withLock { state -> (Result<Int, AppError>, Gate?) in
            let index = min(state.balanceCalls, state.balances.count - 1)
            state.balanceCalls += 1
            return index < 0 ? (.failure(.noConnection), nil) : state.balances[index]
        }
        await gate?.wait()
        return try result.get()
    }

    public func entries(cursor: String?) async throws(AppError) -> CreditPage {
        let (result, gate) = state.withLock { state -> (Result<CreditPage, AppError>, Gate?) in
            let index = min(state.cursors.count, state.pages.count - 1)
            state.cursors.append(cursor)
            return index < 0 ? (.failure(.noConnection), nil) : state.pages[index]
        }
        await gate?.wait()
        return try result.get()
    }

    public func savedBalance(userId: String) -> Int? {
        state.withLock { $0.saved?.userId == userId ? $0.saved?.balance : nil }
    }
    public func saveBalance(_ balance: Int, userId: String) { state.withLock { $0.saved = (userId, balance) } }
    public func clearSavedBalance() { state.withLock { $0.saved = nil } }
}
