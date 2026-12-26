import FlagDomain
import Synchronization
import Types

/// Không MainActor: protocol có hàm đồng bộ.
public final class FakeFeatureFlagsRepository: FeatureFlagsRepository {
    private struct State {
        var results: [Result<[String: Bool], AppError>] = []
        var gates: [Gate?] = []
        var cached: [String: Bool]
        var overrides: [String: Bool] = [:]
        var fetchCount = 0
    }
    private let state: Mutex<State>

    /// Mặc định: chưa có bản lưu, `fetch` báo mất mạng.
    public init(cached: [String: Bool] = [:]) { state = Mutex(State(cached: cached)) }

    /// Kết quả lần lượt của `fetch` (cái cuối lặp lại). `gate` giữ lần gọi tương ứng "đang bay".
    public func enqueue(_ result: Result<[String: Bool], AppError>, gate: Gate? = nil) {
        state.withLock {
            $0.results.append(result)
            $0.gates.append(gate)
        }
    }

    public var fetchCount: Int { state.withLock { $0.fetchCount } }

    public func fetch() async throws(AppError) -> [String: Bool] {
        let (result, gate) = state.withLock { state -> (Result<[String: Bool], AppError>, Gate?) in
            let index = min(state.fetchCount, state.results.count - 1)
            state.fetchCount += 1
            return index < 0 ? (.failure(.noConnection), nil) : (state.results[index], state.gates[index])
        }
        await gate?.wait()
        return try result.get()
    }

    public func cached() -> [String: Bool] { state.withLock { $0.cached } }
    public func save(_ flags: [String: Bool]) { state.withLock { $0.cached = flags } }
    public func overrides() -> [String: Bool] { state.withLock { $0.overrides } }
    public func saveOverrides(_ flags: [String: Bool]) { state.withLock { $0.overrides = flags } }
}
