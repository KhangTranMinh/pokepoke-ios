import PaymentDomain
import Synchronization
import Types

/// Không MainActor, như `FakeCreditRepository`. Lần gọi vượt quá số kết quả đã xếp thì lặp lại cái cuối.
public final class FakePaymentRepository: PaymentRepository {
    public struct Created: Sendable, Equatable {
        public let requestId: String
        public let productId: String
        public init(_ requestId: String, _ productId: String) {
            self.requestId = requestId
            self.productId = productId
        }
    }
    private struct State {
        var catalogs: [(Result<PaymentCatalog, AppError>, Gate?)] = []
        var catalogCalls = 0
        var checkouts: [(Result<PaymentCheckout, AppError>, Gate?)] = []
        var created: [Created] = []
        var payments: [(Result<Payment, AppError>, Gate?)] = []
        var asked: [String] = []
        var pages: [(Result<TransactionPage, AppError>, Gate?)] = []
        var cursors: [String?] = []
        var types: [TransactionFilter] = []
        var subscriptions: [(Result<Subscription?, AppError>, Gate?)] = []
        var subscriptionCalls: [String] = []
        var pending: PendingPayment?
    }
    private let state: Mutex<State>

    public init(pending: PendingPayment? = nil) { state = Mutex(State(pending: pending)) }

    public func enqueueCatalog(_ result: Result<PaymentCatalog, AppError>, gate: Gate? = nil) {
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
    public var types: [TransactionFilter] { state.withLock { $0.types } }

    private static func next<T>(_ list: [(Result<T, AppError>, Gate?)], _ index: Int) -> (Result<T, AppError>, Gate?) {
        list.isEmpty ? (.failure(.noConnection), nil) : list[min(index, list.count - 1)]
    }

    public func catalog() async throws(AppError) -> PaymentCatalog {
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

    public func transactions(type: TransactionFilter, cursor: String?) async throws(AppError) -> TransactionPage {
        let (result, gate) = state.withLock { state in
            let next = Self.next(state.pages, state.cursors.count)
            state.cursors.append(cursor)
            state.types.append(type)
            return next
        }
        await gate?.wait()
        return try result.get()
    }

    /// Một hàng đợi cho cả bốn lời gọi của gói, theo thứ tự gọi.
    public func enqueueSubscription(_ result: Result<Subscription?, AppError>, gate: Gate? = nil) {
        state.withLock { $0.subscriptions.append((result, gate)) }
    }
    /// "get", "cancel", "resume", "change:<planId>".
    public var subscriptionCalls: [String] { state.withLock { $0.subscriptionCalls } }

    public func subscription() async throws(AppError) -> Subscription? { try await nextSubscription("get") }
    public func cancelSubscription() async throws(AppError) -> Subscription? { try await nextSubscription("cancel") }
    public func resumeSubscription() async throws(AppError) -> Subscription? { try await nextSubscription("resume") }
    public func changePlan(to planId: String) async throws(AppError) -> Subscription? {
        try await nextSubscription("change:\(planId)")
    }

    private func nextSubscription(_ call: String) async throws(AppError) -> Subscription? {
        let (result, gate) = state.withLock { state in
            let next = Self.next(state.subscriptions, state.subscriptionCalls.count)
            state.subscriptionCalls.append(call)
            return next
        }
        await gate?.wait()
        return try result.get()
    }

    public func savedPendingPayment() -> PendingPayment? { state.withLock { $0.pending } }
    public func savePendingPayment(_ pending: PendingPayment) { state.withLock { $0.pending = pending } }
    public func clearPendingPayment() { state.withLock { $0.pending = nil } }
}
