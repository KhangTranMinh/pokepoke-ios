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
    /// `processing` sau khi đóng trang: hỏi mỗi 3 giây trong 60 giây, sau đó hỏi chậm khi màn còn hiện.
    public static let maxClosedPolls = 20
    public static let slowPollInterval: Duration = .seconds(10)

    /// Thanh toán chưa có kết quả (đã lưu trên máy).
    public private(set) var pending: PendingPayment?
    /// Trả lời gần nhất của server cho `pending`; nil = chưa biết.
    public private(set) var latest: Payment?
    /// Lần thành công chờ báo lâu nhất; `dismissResult()` khi user đã đọc. Hủy, hết hạn hay bỏ dở thì không báo.
    public var result: PaymentSuccess? { successes.first }
    private var successes: [PaymentSuccess] = []
    /// RootView bind `.sheet(item:)`; đóng sheet → gọi `pageClosed()`.
    public var checkout: CheckoutPage?
    public private(set) var buyingProductId: String?
    public private(set) var purchaseFailure: PurchaseFailure?
    /// Gói đang dùng theo lần đọc gần nhất; nil = chưa biết hoặc không có. Không gọi request riêng.
    public private(set) var planId: String?

    /// Thanh toán đang được thu (thẻ chậm): chỉ lúc này mới hiện dòng "đang xử lý" và khóa nút mua.
    public var processing: Payment? { latest?.status == .processing ? latest : nil }
    /// Không mua khi: đang tạo, trang đang mở, hoặc đang xử lý.
    public var canPurchase: Bool { buyingProductId == nil && checkout == nil && processing == nil }
    /// Tăng mỗi khi một thanh toán mua gói có kết quả cuối (kể cả `canceled`: có thể vì đã có gói).
    public private(set) var finishedPlanPayments = 0

    /// Thanh toán mua gói vừa có kết quả cuối: quyền lợi phải đọc lại.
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
    /// Vòng 3 giây đã hết 60 giây mà vẫn `processing`.
    @ObservationIgnored private var fastPollingEnded = false
    @ObservationIgnored private var succeededIds: Set<String> = []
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
        successes = []
        checkout = nil
        buyingProductId = nil
        purchaseFailure = nil
        fastPollingEnded = false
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

    /// Một lần bấm mua = một `requestId`. `credits`: số credit của gói bấm mua.
    public func purchase(productId: String, credits: Int? = nil) async {
        guard canPurchase else { return }
        await create(productId: productId, requestId: makeRequestId(), credits: credits)
    }

    /// Thử lại cùng lần bấm: cùng `requestId` nên server không tạo giao dịch thứ hai. Nhận `failure` làm tham số
    /// vì alert đóng có thể đã xóa `purchaseFailure` trước khi nút chạy.
    public func retryPurchase(_ failure: PurchaseFailure) async {
        guard canPurchase, failure.canRetry else { return }
        await create(productId: failure.productId, requestId: failure.requestId, credits: failure.credits)
    }

    private func create(productId: String, requestId: String, credits: Int?) async {
        guard let userId else { return }
        buyingProductId = productId  // đặt trước await: bấm hai lần chỉ gửi một
        purchaseFailure = nil
        let generation = userGeneration
        let ticket = credit.ticket()
        do throws(AppError) {
            let created = try await repository.createPayment(requestId: requestId, productId: productId)
            guard generation == userGeneration else { return }
            buyingProductId = nil
            // Server có thể trả thanh toán đang xử lý của sản phẩm khác: số credit vừa bấm không phải của nó.
            let paidCredits =
                created.payment.productId == productId
                ? credits : (pending?.paymentId == created.payment.id ? pending?.credits : nil)
            guard !created.payment.status.isFinal else {
                return finish(created.payment, credits: paidCredits, ticket: ticket)
            }
            revision += 1  // câu trả lời đang bay của giao dịch trước không còn dùng
            let next = PendingPayment(userId: userId, paymentId: created.payment.id, credits: paidCredits)
            pending = next
            repository.savePendingPayment(next)  // lưu trước khi mở trang: app bị tắt vẫn hỏi lại được
            latest = created.payment
            checkout = CheckoutPage(id: created.payment.id, url: created.url)
            startPolling()
        } catch {
            guard generation == userGeneration else { return }
            buyingProductId = nil
            switch error {
            // Cờ vừa tắt: HTTPClient đã báo FeatureFlagsStore, app tự rời màn và hiện "Tính năng tạm dừng".
            case .cancelled, .server(status: 403, code: "feature_disabled"): break
            default:
                purchaseFailure = PurchaseFailure(
                    requestId: requestId, productId: productId, error: error, credits: credits)
            }
        }
    }

    /// Màn gói vừa đọc hoặc đổi gói.
    public func planLoaded(_ subscription: Subscription?) {
        planId = subscription.flatMap { $0.status == .expired ? nil : $0.planId }
    }

    /// User đã đọc: giờ mới bỏ bản lưu (app bị tắt trước đó thì lần sau hỏi lại và báo lại).
    public func dismissResult() {
        guard !successes.isEmpty else { return }
        let told = successes.removeFirst()
        if repository.savedPendingPayment()?.paymentId == told.payment.id { repository.clearPendingPayment() }
    }

    public func dismissFailure() { purchaseFailure = nil }

    // MARK: - Hỏi kết quả

    /// Sheet đã đóng (Done, vuốt xuống, hay app tự đóng): đóng trang không cho biết kết quả → hỏi server.
    public func pageClosed() async {
        guard checkout == nil else { return }
        polling?.cancel()
        await refresh()
    }

    /// Đóng trang, mở app, đăng nhập, vào foreground, mở màn. `processing` thì tiếp tục hỏi.
    public func refresh() async {
        await check()
        if checkout == nil, processing != nil { startPolling() }
    }

    /// Chạy khi dòng "đang xử lý" đang hiện (`.task` của nó): hỏi chậm sau khi vòng 3 giây dừng.
    public func followProcessing() async {
        while !Task.isCancelled, processing != nil {
            do { try await sleep(Self.slowPollInterval) } catch { return }
            guard !Task.isCancelled else { return }
            if fastPollingEnded { await check() }
        }
    }

    private func check() async {
        guard let asked = pending else { return }
        revision += 1
        let current = revision
        let generation = userGeneration
        let ticket = credit.ticket()
        do throws(AppError) {
            let payment = try await repository.payment(id: asked.paymentId)
            // `succeeded` là kết quả cuối: nhận cả khi đã có lần hỏi / lần bấm mới hơn, để không mất thông báo.
            guard generation == userGeneration, current == revision || payment.status == .succeeded else { return }
            if payment.status.isFinal {
                finish(payment, credits: asked.credits, ticket: ticket)
            } else {
                latest = payment
            }
        } catch {
            guard current == revision else { return }
            switch error {
            case .cancelled: break
            case .notFound: forget()  // giao dịch không còn (mất theo tài khoản)
            // Mất mạng...: không báo gì, lần sau hỏi lại.
            default: log.error("payment lỗi: \(String(describing: error))")
            }
        }
    }

    private func finish(_ payment: Payment, credits: Int?, ticket: CreditStore.Ticket) {
        let succeeded = payment.status == .succeeded
        if succeeded, succeededIds.contains(payment.id) { return }
        if pending?.paymentId == payment.id { forget(keepingSaved: succeeded) }
        if payment.isPlan {
            finishedPlanPayments += 1
            onPlanPayment?()
        }
        guard succeeded else { return }
        succeededIds.insert(payment.id)
        successes.append(PaymentSuccess(payment: payment, credits: credits))
        if let balance = payment.creditBalance {
            credit.update(balance: balance, ticket: ticket)
        } else {
            Task { await credit.refresh() }
        }
    }

    private func forget(keepingSaved: Bool = false) {
        pending = nil
        latest = nil
        checkout = nil
        if !keepingSaved { repository.clearPendingPayment() }
        polling?.cancel()
    }

    /// Trang mở: hỏi tới khi có kết quả cuối. Trang đóng: chỉ hỏi khi `processing`, tối đa `maxClosedPolls` lần.
    private func startPolling() {
        polling?.cancel()
        fastPollingEnded = false
        let sleep = sleep
        polling = Task { [weak self] in
            var closedPolls = 0
            while !Task.isCancelled {
                do { try await sleep(Self.pollInterval) } catch { return }
                guard let self, !Task.isCancelled, pending != nil else { return }
                if checkout == nil {
                    guard processing != nil else { return }
                    guard closedPolls < Self.maxClosedPolls else {
                        fastPollingEnded = true
                        return
                    }
                    closedPolls += 1
                }
                await check()
            }
        }
    }
}
