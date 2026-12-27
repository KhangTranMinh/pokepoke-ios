import AuthDomain
import Foundation
import Observation
import PaymentDomain
import Types

/// Màn gói subscription (api.md §19.3). Mua đi qua `PaymentStore` như nạp credit; hủy / nối lại / đổi gói gọi thẳng.
@MainActor @Observable
public final class SubscriptionViewModel {
    public enum Phase: Equatable {
        case loading
        case loaded
        case failed(AppError)
    }

    /// Chờ thêm sau mốc hết kỳ: server xử lý bằng job 10 giây.
    static let deadlineSlack: TimeInterval = 2
    static let minimumReloadWait: TimeInterval = 10

    public private(set) var phase: Phase = .loading
    public private(set) var plans: [SubscriptionPlan] = []
    public private(set) var benefits: [PlanBenefit] = []
    public private(set) var subscription: Subscription? {
        didSet { payments.planLoaded(subscription) }
    }
    /// Đang hủy / nối lại / đổi gói.
    public private(set) var isWorking = false
    /// Lỗi của hủy / nối lại / đổi gói.
    public var error: AppError?

    public var offers: [PlanOffer] { PlanOffer.offers(plans: plans, subscription: subscription) }

    public let payments: PaymentStore
    @ObservationIgnored private let repository: any PaymentRepository
    @ObservationIgnored private let session: SessionStore
    /// Màn thuộc về user này; đổi user thì mọi kết quả tới sau bị bỏ.
    @ObservationIgnored private let owner: String?
    @ObservationIgnored private let now: @Sendable () -> Date
    @ObservationIgnored private let sleep: @Sendable (Duration) async throws -> Void
    /// Gói vừa được đọc lại hoặc đổi: quyền lợi ở nơi khác (giao diện, khung) đọc lại theo.
    @ObservationIgnored private let planChanged: @MainActor () async -> Void
    /// Tăng khi tải và khi thao tác: câu trả lời cũ hơn bị bỏ.
    @ObservationIgnored private var revision = 0

    public init(
        repository: any PaymentRepository, payments: PaymentStore, session: SessionStore,
        planChanged: @escaping @MainActor () async -> Void = {},
        now: @escaping @Sendable () -> Date = Date.init,
        sleep: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }
    ) {
        self.repository = repository
        self.payments = payments
        self.session = session
        self.planChanged = planChanged
        self.now = now
        self.sleep = sleep
        owner = session.session?.userId
    }

    private var isOwnerCurrent: Bool { session.session?.userId == owner }

    /// `.task` của màn: thanh toán đang chờ, rồi gói.
    public func start() async {
        async let pending: Void = payments.refresh()
        await load()
        await pending
    }

    public func load() async {
        revision += 1
        let current = revision
        if phase != .loaded { phase = .loading }
        do throws(AppError) {
            let catalog = try await repository.catalog()
            let subscription = try await repository.subscription()
            guard current == revision, isOwnerCurrent else { return }
            plans = catalog.plans
            benefits = catalog.benefits
            self.subscription = subscription
            phase = .loaded
            await planChanged()
        } catch .cancelled {
        } catch {
            guard current == revision, isOwnerCurrent else { return }
            if phase != .loaded { phase = .failed(error) }
        }
    }

    // MARK: - Mua

    public func subscribe(_ planId: String) async {
        guard !isWorking else { return }
        await payments.purchase(productId: planId)
        await reloadIfAlreadySubscribed()
    }

    public func retryPurchase() async {
        guard !isWorking else { return }
        await payments.retryPurchase()
        await reloadIfAlreadySubscribed()
    }

    /// `409 subscription_exists`: gói trên màn đã cũ.
    private func reloadIfAlreadySubscribed() async {
        if payments.purchaseFailure?.canRetry == false { await load() }
    }

    /// Thanh toán vừa có kết quả. `canceled` không có lý do nghĩa là đã có gói rồi → vẫn tải lại.
    public func paymentFinished() async {
        guard payments.result != nil else { return }
        await load()
    }

    // MARK: - Hủy / nối lại / đổi gói

    public func cancel() async {
        await perform { repository throws(AppError) in try await repository.cancelSubscription() }
    }

    public func resume() async {
        await perform { repository throws(AppError) in try await repository.resumeSubscription() }
    }

    public func changePlan(to planId: String) async {
        await perform { repository throws(AppError) in try await repository.changePlan(to: planId) }
    }

    private func perform(
        _ operation: @Sendable (any PaymentRepository) async throws(AppError) -> Subscription?
    ) async {
        guard !isWorking else { return }
        isWorking = true
        defer { isWorking = false }
        revision += 1
        do throws(AppError) {
            let changed = try await operation(repository)
            guard isOwnerCurrent else { return }
            revision += 1  // lần tải bắt đầu trước khi server đổi không được ghi đè
            subscription = changed
            await planChanged()
        } catch {
            guard isOwnerCurrent else { return }
            switch error {
            // Cờ vừa tắt: HTTPClient đã báo FeatureFlagsStore, app tự rời màn.
            case .cancelled, .server(status: 403, code: "feature_disabled"): break
            case .server(status: 409, _):
                self.error = error
                await load()
            default: self.error = error
            }
        }
    }

    // MARK: - Tự tải lại khi hết kỳ

    /// `.task(id: subscription)`: qua mốc thì hỏi lại server (kỳ test chỉ vài phút). Không tự coi là hết hạn.
    public func followDeadline() async {
        while !Task.isCancelled, let deadline = subscription?.nextDeadline {
            let wait = max(deadline.timeIntervalSince(now()) + Self.deadlineSlack, Self.minimumReloadWait)
            do { try await sleep(.seconds(wait)) } catch { return }
            guard !Task.isCancelled else { return }
            await load()
        }
    }
}
