import Core
import Domain
import Foundation
import Synchronization

// Fake repository cho test ViewModel / store. MainActor: test (@MainActor) đặt kết quả rồi gọi, không cần await.
// Method async của class MainActor thỏa được requirement async của protocol Sendable.

@MainActor
public final class FakePokemonRepository: PokemonRepository {
    public var pages: [Int: Result<PokemonPage, AppError>] = [:]  // theo offset; thiếu → .notFound
    public var searchResult: Result<SearchOutcome, AppError> = .success(.notFound)
    public var detailResult: Result<Snapshot<PokemonDetail>, AppError> = .failure(.notFound)
    public private(set) var pageCalls: [Int] = []
    public private(set) var searchCalls: [String] = []

    public nonisolated init() {}

    public func page(offset: Int) async throws(AppError) -> PokemonPage {
        pageCalls.append(offset)
        return try (pages[offset] ?? .failure(.notFound)).get()
    }

    public func search(_ query: String) async throws(AppError) -> SearchOutcome {
        searchCalls.append(query)
        return try searchResult.get()
    }

    public func detail(id: Int) async throws(AppError) -> Snapshot<PokemonDetail> { try detailResult.get() }
}

@MainActor
public final class FakeFavouritesRepository: FavouritesRepository {
    public var cachedItems: [FavouritePokemon] = []
    public var fetchResult: Result<[FavouritePokemon], AppError> = .success([])
    public var addError: AppError?
    /// `fetch` chờ cổng này (giữ sync "đang bay").
    public var fetchGate: Gate?
    public var removeError: AppError?
    public private(set) var fetchCount = 0
    public private(set) var added: [Int] = []
    public private(set) var removed: [Int] = []
    public private(set) var clearCount = 0

    public nonisolated init() {}

    public func cached() async throws(AppError) -> [FavouritePokemon] { cachedItems }

    public func fetch() async throws(AppError) -> [FavouritePokemon] {
        fetchCount += 1
        await Task.yield()  // để test thấy được trạng thái "đang sync"
        await fetchGate?.wait()
        return try fetchResult.get()
    }

    public func add(_ pokemon: PokemonSummary, addedAt: Date) async throws(AppError) {
        added.append(pokemon.id)
        if let addError { throw addError }
    }

    public func remove(pokemonId: Int) async throws(AppError) {
        removed.append(pokemonId)
        if let removeError { throw removeError }
    }

    public func clearCache() async { clearCount += 1 }
}

@MainActor
public final class FakeAuthRepository: AuthRepository {
    public nonisolated let initialSession: Session?
    public var currentToken: String?
    public var loginResult: Result<Session, AppError> = .failure(.unknown)
    public var sessionsResult: Result<[DeviceSession], AppError> = .success([])
    public var accountResult: Result<Session, AppError> = .failure(.unknown)
    public var revokeResult: Result<Void, AppError> = .success(())
    public private(set) var revokedIds: [String] = []
    public private(set) var logoutCount = 0
    public private(set) var clearCount = 0

    public nonisolated init(session: Session? = nil, token: String? = nil) {
        initialSession = session
        currentToken = token
    }

    public nonisolated func storedSession() -> Session? { initialSession }
    public func token() async -> String? { currentToken }

    public func login(googleIdToken: String) async throws(AppError) -> Session {
        let session = try loginResult.get()
        currentToken = "token-\(googleIdToken)"
        return session
    }

    public func logout() async throws(AppError) { logoutCount += 1 }
    public func clearLocal() async { clearCount += 1; currentToken = nil }
    public func refreshAccount() async throws(AppError) -> Session { try accountResult.get() }
    public func sessions() async throws(AppError) -> [DeviceSession] { try sessionsResult.get() }
    public func revokeSession(id: String) async throws(AppError) {
        revokedIds.append(id)
        try revokeResult.get()
    }
}

public enum Fixtures {
    public static func creditEntry(_ id: Int) -> CreditEntry {
        CreditEntry(id: id, amount: 1, balanceAfter: id, reason: .welcome, createdAt: Date(timeIntervalSince1970: 0))
    }

    public static func creditPage(_ ids: [Int], next: String? = nil) -> CreditPage {
        CreditPage(items: ids.map { creditEntry($0) }, nextCursor: next)
    }

    public static func summary(_ id: Int, name: String? = nil) -> PokemonSummary {
        let base = "https://dev.pokepoke-khang.duckdns.org/images"
        return PokemonSummary(
            id: id, name: name ?? "pokemon-\(id)",
            imageURL: URL(string: "\(base)/artwork/\(id).png") ?? URL(fileURLWithPath: "/"),
            thumbnailURL: URL(string: "\(base)/thumb/\(id).png") ?? URL(fileURLWithPath: "/"))
    }

    public static func summaries(_ ids: ClosedRange<Int>) -> [PokemonSummary] { ids.map { summary($0) } }

    public static func session(_ userId: String = "u1") -> Session {
        Session(userId: userId, email: "ash@example.com", displayName: "Ash", loggedInAt: Date(timeIntervalSince1970: 0))
    }

    public static func favourite(_ id: Int, at seconds: TimeInterval = 0) -> FavouritePokemon {
        FavouritePokemon(pokemon: summary(id), addedAt: Date(timeIntervalSince1970: seconds))
    }
}

@MainActor
public final class FakeHeartbeatRepository: HeartbeatRepository {
    public var id = "install-1"
    public var last: HeartbeatRecord?
    public var sendError: AppError?
    public private(set) var sent: [(info: HeartbeatDeviceInfo, installationId: String)] = []
    public private(set) var saved: [HeartbeatRecord] = []

    public nonisolated init() {}

    public func installationId() async -> String { id }
    public func lastSent() async -> HeartbeatRecord? { last }

    public func send(_ info: HeartbeatDeviceInfo, installationId: String) async throws(AppError) {
        sent.append((info, installationId))
        await Task.yield()  // để test có thể gọi trigger chồng nhau
        if let sendError { throw sendError }
    }

    public func saveLastSent(_ record: HeartbeatRecord) async {
        saved.append(record)
        last = record
    }
}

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

@MainActor
public final class FakeAppConfigRepository: AppConfigRepository {
    /// Mặc định như server chưa cấu hình: không chặn, không banner.
    public var result: Result<AppUpdateInfo, AppError>

    public nonisolated init(_ info: AppUpdateInfo = AppUpdateInfo(minVersion: "0.0.0", latestVersion: nil, updateURL: nil)) {
        result = .success(info)
    }

    public nonisolated init(error: AppError) { result = .failure(error) }

    public func updateInfo() async throws(AppError) -> AppUpdateInfo { try result.get() }
}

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

/// Không MainActor, như `FakeCreditRepository`.
public final class FakeQuizRepository: QuizRepository {
    public struct Answer: Sendable, Equatable {
        public let quizId: Int
        public let optionId: Int
        public init(_ quizId: Int, _ optionId: Int) {
            self.quizId = quizId
            self.optionId = optionId
        }
    }
    private struct State {
        var batches: [(Result<QuizBatch, AppError>, Gate?)] = []
        var loads = 0
        var outcomes: [(Result<QuizAnswerOutcome, AppError>, Gate?)] = []
        var answers: [Answer] = []
    }
    private let state = Mutex(State())

    public init() {}

    /// Kết quả lần lượt của `random` (cái cuối lặp lại). `gate` giữ lần gọi tương ứng "đang bay".
    public func enqueueBatch(_ result: Result<QuizBatch, AppError>, gate: Gate? = nil) {
        state.withLock { $0.batches.append((result, gate)) }
    }

    /// Như `enqueueBatch`, cho `answer`.
    public func enqueueAnswer(_ result: Result<QuizAnswerOutcome, AppError>, gate: Gate? = nil) {
        state.withLock { $0.outcomes.append((result, gate)) }
    }

    public var loads: Int { state.withLock { $0.loads } }
    public var answers: [Answer] { state.withLock { $0.answers } }

    public func random() async throws(AppError) -> QuizBatch {
        let (result, gate) = state.withLock { state -> (Result<QuizBatch, AppError>, Gate?) in
            let index = min(state.loads, state.batches.count - 1)
            state.loads += 1
            return index < 0 ? (.failure(.noConnection), nil) : state.batches[index]
        }
        await gate?.wait()
        return try result.get()
    }

    public func answer(quizId: Int, optionId: Int) async throws(AppError) -> QuizAnswerOutcome {
        let (result, gate) = state.withLock { state -> (Result<QuizAnswerOutcome, AppError>, Gate?) in
            let index = min(state.answers.count, state.outcomes.count - 1)
            state.answers.append(Answer(quizId, optionId))
            return index < 0 ? (.failure(.noConnection), nil) : state.outcomes[index]
        }
        await gate?.wait()
        return try result.get()
    }
}

/// Không MainActor, như `FakeQuizRepository`.
public final class FakeChatRepository: ChatRepository {
    public struct Sent: Sendable, Equatable {
        public let messageId: String
        public let text: String
        public let context: String
        public init(_ messageId: String, _ text: String, _ context: String) {
            self.messageId = messageId
            self.text = text
            self.context = context
        }
    }
    private struct State {
        var intros: [(Result<ChatIntro, AppError>, Gate?)] = []
        var introLoads = 0
        var replies: [(Result<ChatReply, AppError>, Gate?)] = []
        var sent: [Sent] = []
    }
    private let state = Mutex(State())

    public init() {}

    /// Kết quả lần lượt của `intro` (cái cuối lặp lại). `gate` giữ lần gọi tương ứng "đang bay".
    public func enqueueIntro(_ result: Result<ChatIntro, AppError>, gate: Gate? = nil) {
        state.withLock { $0.intros.append((result, gate)) }
    }

    /// Như `enqueueIntro`, cho `send`.
    public func enqueueReply(_ result: Result<ChatReply, AppError>, gate: Gate? = nil) {
        state.withLock { $0.replies.append((result, gate)) }
    }

    public var introLoads: Int { state.withLock { $0.introLoads } }
    public var sent: [Sent] { state.withLock { $0.sent } }

    public func intro() async throws(AppError) -> ChatIntro {
        let (result, gate) = state.withLock { state -> (Result<ChatIntro, AppError>, Gate?) in
            let index = min(state.introLoads, state.intros.count - 1)
            state.introLoads += 1
            return index < 0 ? (.failure(.noConnection), nil) : state.intros[index]
        }
        await gate?.wait()
        return try result.get()
    }

    public func send(messageId: String, text: String, context: String) async throws(AppError) -> ChatReply {
        let (result, gate) = state.withLock { state -> (Result<ChatReply, AppError>, Gate?) in
            let index = min(state.sent.count, state.replies.count - 1)
            state.sent.append(Sent(messageId, text, context))
            return index < 0 ? (.failure(.noConnection), nil) : state.replies[index]
        }
        await gate?.wait()
        return try result.get()
    }
}

/// Không MainActor, như `FakeCreditRepository`. Lần gọi vượt quá số kết quả đã xếp thì lặp lại cái cuối.
public final class FakeStoreRepository: StoreRepository {
    public struct Created: Sendable, Equatable {
        public let requestId: String
        public let productId: String
        public init(_ requestId: String, _ productId: String) {
            self.requestId = requestId
            self.productId = productId
        }
    }
    private struct State {
        var catalogs: [(Result<StoreCatalog, AppError>, Gate?)] = []
        var catalogCalls = 0
        var checkouts: [(Result<PaymentCheckout, AppError>, Gate?)] = []
        var created: [Created] = []
        var payments: [(Result<Payment, AppError>, Gate?)] = []
        var asked: [String] = []
        var pages: [(Result<TransactionPage, AppError>, Gate?)] = []
        var cursors: [String?] = []
        var pending: PendingPayment?
    }
    private let state: Mutex<State>

    public init(pending: PendingPayment? = nil) { state = Mutex(State(pending: pending)) }

    public func enqueueCatalog(_ result: Result<StoreCatalog, AppError>, gate: Gate? = nil) {
        state.withLock { $0.catalogs.append((result, gate)) }
    }
    public func enqueueCheckout(_ result: Result<PaymentCheckout, AppError>, gate: Gate? = nil) {
        state.withLock { $0.checkouts.append((result, gate)) }
    }
    public func enqueuePayment(_ result: Result<Payment, AppError>, gate: Gate? = nil) {
        state.withLock { $0.payments.append((result, gate)) }
    }
    public func enqueuePage(_ result: Result<TransactionPage, AppError>, gate: Gate? = nil) {
        state.withLock { $0.pages.append((result, gate)) }
    }

    public var created: [Created] { state.withLock { $0.created } }
    /// `paymentId` của từng lần hỏi.
    public var asked: [String] { state.withLock { $0.asked } }
    public var cursors: [String?] { state.withLock { $0.cursors } }

    private static func next<T>(_ list: [(Result<T, AppError>, Gate?)], _ index: Int) -> (Result<T, AppError>, Gate?) {
        list.isEmpty ? (.failure(.noConnection), nil) : list[min(index, list.count - 1)]
    }

    public func catalog() async throws(AppError) -> StoreCatalog {
        let (result, gate) = state.withLock { state in
            defer { state.catalogCalls += 1 }
            return Self.next(state.catalogs, state.catalogCalls)
        }
        await gate?.wait()
        return try result.get()
    }

    public func createPayment(requestId: String, productId: String) async throws(AppError) -> PaymentCheckout {
        let (result, gate) = state.withLock { state in
            let next = Self.next(state.checkouts, state.created.count)
            state.created.append(Created(requestId, productId))
            return next
        }
        await gate?.wait()
        return try result.get()
    }

    public func payment(id: String) async throws(AppError) -> Payment {
        let (result, gate) = state.withLock { state in
            let next = Self.next(state.payments, state.asked.count)
            state.asked.append(id)
            return next
        }
        await gate?.wait()
        return try result.get()
    }

    public func transactions(cursor: String?) async throws(AppError) -> TransactionPage {
        let (result, gate) = state.withLock { state in
            let next = Self.next(state.pages, state.cursors.count)
            state.cursors.append(cursor)
            return next
        }
        await gate?.wait()
        return try result.get()
    }

    public func savedPendingPayment() -> PendingPayment? { state.withLock { $0.pending } }
    public func savePendingPayment(_ pending: PendingPayment) { state.withLock { $0.pending = pending } }
    public func clearPendingPayment() { state.withLock { $0.pending = nil } }
}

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
