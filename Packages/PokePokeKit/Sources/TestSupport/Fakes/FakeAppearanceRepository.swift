import AppearanceDomain
import Synchronization
import Types

/// Không MainActor, như `FakePaymentRepository`. Lần gọi vượt quá số kết quả đã xếp thì lặp lại cái cuối.
public final class FakeAppearanceRepository: AppearanceRepository {
    private struct State {
        var gets: [(Result<Appearance, AppError>, Gate?)] = []
        var getCalls = 0
        var updates: [(Result<AppearanceUpdateOutcome, AppError>, Gate?)] = []
        var sent: [AppearanceSelection] = []
        var saved: (userId: String, appearance: Appearance)?
    }
    private let state: Mutex<State>

    public init(saved: Appearance? = nil, userId: String = "u1") {
        state = Mutex(State(saved: saved.map { (userId, $0) }))
    }

    public func enqueue(_ result: Result<Appearance, AppError>, gate: Gate? = nil) {
        state.withLock { $0.gets.append((result, gate)) }
    }
    public func enqueueUpdate(_ result: Result<AppearanceUpdateOutcome, AppError>, gate: Gate? = nil) {
        state.withLock { $0.updates.append((result, gate)) }
    }

    public var getCalls: Int { state.withLock { $0.getCalls } }
    /// Body của từng lần PUT.
    public var sent: [AppearanceSelection] { state.withLock { $0.sent } }
    public var stored: Appearance? { state.withLock { $0.saved?.appearance } }

    private static func next<T>(_ list: [(Result<T, AppError>, Gate?)], _ index: Int) -> (Result<T, AppError>, Gate?) {
        list.isEmpty ? (.failure(.noConnection), nil) : list[min(index, list.count - 1)]
    }

    public func appearance() async throws(AppError) -> Appearance {
        let (result, gate) = state.withLock { state in
            defer { state.getCalls += 1 }
            return Self.next(state.gets, state.getCalls)
        }
        await gate?.wait()
        return try result.get()
    }

    public func update(_ selection: AppearanceSelection) async throws(AppError) -> AppearanceUpdateOutcome {
        let (result, gate) = state.withLock { state in
            let next = Self.next(state.updates, state.sent.count)
            state.sent.append(selection)
            return next
        }
        await gate?.wait()
        return try result.get()
    }

    public func savedAppearance(userId: String) -> Appearance? {
        state.withLock { $0.saved?.userId == userId ? $0.saved?.appearance : nil }
    }
    public func saveAppearance(_ appearance: Appearance, userId: String) {
        state.withLock { $0.saved = (userId, appearance) }
    }
    public func clearSavedAppearance() { state.withLock { $0.saved = nil } }
}
