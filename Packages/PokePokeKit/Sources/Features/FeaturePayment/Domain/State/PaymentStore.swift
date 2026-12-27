import CreditDomain
import Foundation
import Observation
import Types
import os

/// Thanh toán của user đang đăng nhập (api.md §19.2), sống cùng app: trang thanh toán không gọi lại app nên
/// app tự hỏi server (mỗi 3 giây khi trang mở, khi đóng trang, khi mở lại app).
@MainActor @Observable
public final class PaymentStore {
    public static let pollInterval: Duration = .seconds(3)
    /// `processing` sau khi đóng trang: hỏi tối đa 60 giây rồi để user tự làm mới.
    public static let maxClosedPolls = 20

    /// Thanh toán chưa có kết quả (đã lưu trên máy).
    public private(set) var pending: PendingPayment?
    /// Trả lời gần nhất của server cho `pending`; nil = chưa biết.
    public private(set) var latest: Payment?
    /// Thanh toán vừa có kết quả cuối.
    public private(set) var result: Payment?
    /// RootView bind `.sheet(item:)`; đóng sheet → gọi `pageClosed()`.
    public var checkout: CheckoutPage?
    public private(set) var buyingProductId: String?
    public private(set) var purchaseFailure: PurchaseFailure?
    public private(set) var isChecking = false
    /// Lần hỏi gần nhất lỗi (mất mạng...).
    public private(set) var checkFailed = false
    /// Gói đang dùng theo lần đọc gần nhất; nil = chưa biết hoặc không có. Không gọi request riêng.
    public private(set) var planId: String?

    /// Không mua khi: đang tạo, trang đang mở, hoặc giao dịch trước còn đang xử lý / đang được hỏi lần đầu.
    public var canPurchase: Bool {
        buyingProductId == nil && checkout == nil && latest?.status != .processing
            && !(pending != nil && latest == nil && isChecking)
    }

    /// Thanh toán mua gói vừa có kết quả (kể cả `canceled`: có thể vì đã có gói): quyền lợi phải đọc lại.
    @ObservationIgnored public var onPlanPayment: (@MainActor () -> Void)?

    @ObservationIgnored private let repository: any PaymentRepository
    @ObservationIgnored private let credit: CreditStore
    @ObservationIgnored private let currentUserId: @MainActor () -> String?
    @ObservationIgnored private let makeRequestId: @Sendable () -> String
    @ObservationIgnored private let sleep: @Sendable (Duration) async throws -> Void
    @ObservationIgnored private var userId: String?
    /// Tăng mỗi lần đổi user.
    @ObservationIgnored private var userGeneration = 0
    /// Tăng mỗi lần bắt đầu hỏi: chỉ nhận câu trả lời của lần hỏi mới nhất.
    @ObservationIgnored private var revision = 0
    @ObservationIgnored private var polling: Task<Void, Never>?
    private let log = Logger(subsystem: "pokepoke", category: "Payment")

    public init(
        repository: any PaymentRepository, credit: CreditStore, userId: @escaping @MainActor () -> String?,
        makeRequestId: @escaping @Sendable () -> String = { UUID().uuidString },
        sleep: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }
    ) {
        self.repository = repository
        self.credit = credit
        currentUserId = userId
        self.makeRequestId = makeRequestId
        self.sleep = sleep
        restore()
    }

    /// Đăng nhập / đăng xuất / 401. Đăng xuất thì xóa luôn bản lưu.
    public func userChanged() {
        userGeneration += 1
        revision += 1
        polling?.cancel()
        latest = nil
        result = nil
        checkout = nil
        buyingProductId = nil
        purchaseFailure = nil
        isChecking = false
        checkFailed = false
        planId = nil
        restore()
    }

    private func restore() {
        userId = currentUserId()
        guard let userId else {
            pending = nil
            repository.clearPendingPayment()
            return
        }
        let saved = repository.savedPendingPayment()
        pending = saved?.userId == userId ? saved : nil
    }

    // MARK: - Mua

    /// Một lần bấm mua = một `requestId`.
    public func purchase(productId: String) async {
        guard canPurchase else { return }
        await create(productId: productId, requestId: makeRequestId())
    }

    /// Thử lại cùng lần bấm: cùng `requestId` nên server không tạo giao dịch thứ hai.
    public func retryPurchase() async {
        guard canPurchase, let failure = purchaseFailure, failure.canRetry else { return }
        await create(productId: failure.productId, requestId: failure.requestId)
    }

    private func create(productId: String, requestId: String) async {
        guard let userId else { return }
        buyingProductId = productId  // đặt trước await: bấm hai lần chỉ gửi một
        purchaseFailure = nil
        result = nil
        let generation = userGeneration
        let ticket = credit.ticket()
        do throws(AppError) {
            let created = try await repository.createPayment(requestId: requestId, productId: productId)
            guard generation == userGeneration else { return }
            buyingProductId = nil
            guard !created.payment.status.isFinal else { return finish(created.payment, ticket: ticket) }
            revision += 1  // câu trả lời đang bay của giao dịch trước không còn dùng
            isChecking = false
            checkFailed = false
            let next = PendingPayment(
                userId: userId, paymentId: created.payment.id, productId: productId, checkoutURL: created.url)
            pending = next
            repository.savePendingPayment(next)  // lưu trước khi mở trang: app bị tắt vẫn hỏi lại được
            latest = created.payment
            openPage()
        } catch {
            guard generation == userGeneration else { return }
            buyingProductId = nil
            switch error {
            // Cờ vừa tắt: HTTPClient đã báo FeatureFlagsStore, app tự rời màn và hiện "Tính năng tạm dừng".
            case .cancelled, .server(status: 403, code: "feature_disabled"): break
            default: purchaseFailure = PurchaseFailure(requestId: requestId, productId: productId, error: error)
            }
        }
    }

    /// Mở (lại) trang của giao dịch đang chờ.
    public func openPage() {
        guard let pending else { return }
        checkout = CheckoutPage(id: pending.paymentId, url: pending.checkoutURL)
        startPolling()
    }

    /// Màn gói vừa đọc hoặc đổi gói.
    public func planLoaded(_ subscription: Subscription?) {
        planId = subscription.flatMap { $0.status == .expired ? nil : $0.planId }
    }

    public func dismissResult() { result = nil }

    public func dismissFailure() { purchaseFailure = nil }

    // MARK: - Hỏi kết quả

    /// Sheet đã đóng (Done, vuốt xuống, hay app tự đóng): đóng trang không cho biết kết quả → hỏi server.
    public func pageClosed() async {
        guard checkout == nil else { return }
        polling?.cancel()
        await refresh()
    }

    /// Đóng trang, mở app, vào foreground, nút "Kiểm tra lại". `processing` thì tiếp tục hỏi.
    public func refresh() async {
        await check()
        if checkout == nil, latest?.status == .processing { startPolling() }
    }

    private func check() async {
        guard let asked = pending else { return }
        revision += 1
        let current = revision
        let ticket = credit.ticket()
        isChecking = true
        do throws(AppError) {
            let payment = try await repository.payment(id: asked.paymentId)
            guard current == revision else { return }
            isChecking = false
            checkFailed = false
            if payment.status.isFinal { finish(payment, ticket: ticket) } else { latest = payment }
        } catch {
            guard current == revision else { return }
            isChecking = false
            switch error {
            case .cancelled: break
            case .notFound: forget()  // giao dịch không còn (mất theo tài khoản)
            default:
                checkFailed = true
                log.error("payment lỗi: \(String(describing: error))")
            }
        }
    }

    private func finish(_ payment: Payment, ticket: CreditStore.Ticket) {
        if pending?.paymentId == payment.id { forget() }
        result = payment
        if [SubscriptionPlan.monthly, SubscriptionPlan.yearly].contains(payment.productId) { onPlanPayment?() }
        guard payment.status == .succeeded else { return }
        if let balance = payment.creditBalance {
            credit.update(balance: balance, ticket: ticket)
        } else {
            Task { await credit.refresh() }
        }
    }

    private func forget() {
        pending = nil
        latest = nil
        checkFailed = false
        checkout = nil
        repository.clearPendingPayment()
        polling?.cancel()
    }

    /// Trang mở: hỏi tới khi có kết quả cuối. Trang đóng: chỉ hỏi khi `processing`, tối đa `maxClosedPolls` lần.
    private func startPolling() {
        polling?.cancel()
        let sleep = sleep
        polling = Task { [weak self] in
            var closedPolls = 0
            while !Task.isCancelled {
                do { try await sleep(Self.pollInterval) } catch { return }
                guard let self, !Task.isCancelled, pending != nil else { return }
                if checkout == nil {
                    guard latest?.status == .processing, closedPolls < Self.maxClosedPolls else { return }
                    closedPolls += 1
                }
                await check()
            }
        }
    }
}
