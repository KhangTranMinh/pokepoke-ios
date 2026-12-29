import Observation
import PaymentDomain

/// Quyết định lúc nào đưa alert ra. SwiftUI bỏ mất alert đưa lên khi một sheet còn đang hiện hay đang đóng, nên
/// chờ tới khi không còn gì che (`canPresent`). Kết quả chỉ mất khi user bấm nút: bị gỡ giữa chừng thì hiện lại.
@MainActor @Observable
public final class PaymentAlertPresenter {
    public static let retryInterval: Duration = .milliseconds(300)

    public let payments: PaymentStore
    private var shown: PaymentAlert?
    @ObservationIgnored private let canPresent: @MainActor () -> Bool
    private let canStay: @MainActor () -> Bool
    @ObservationIgnored private let sleep: @Sendable (Duration) async throws -> Void

    public init(
        payments: PaymentStore, canPresent: @escaping @MainActor () -> Bool,
        canStay: @escaping @MainActor () -> Bool = { true },
        sleep: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }
    ) {
        self.payments = payments
        self.canPresent = canPresent
        self.canStay = canStay
        self.sleep = sleep
    }

    /// Cái cần báo; thành công trước, lỗi sau.
    public var next: PaymentAlert? {
        payments.result.map(PaymentAlert.success) ?? payments.purchaseFailure.map(PaymentAlert.failure)
    }

    /// Alert đang hiện. nil khi không còn đúng (đăng xuất, đổi user) hay không được ở lại (bắt buộc cập nhật).
    public var current: PaymentAlert? {
        guard let shown, canStay() else { return nil }
        let stillThere =
            switch shown {
            case .success(let success): payments.result == success
            case .failure(let failure): payments.purchaseFailure == failure
            }
        return stillThere ? shown : nil
    }

    /// `.task(id: next)`. Luôn chờ một nhịp trước lần xét đầu: sheet vừa được lệnh đóng còn đang trên màn.
    public func present() async {
        if current == nil { shown = nil }
        while !Task.isCancelled, shown == nil, next != nil {
            do { try await sleep(Self.retryInterval) } catch { return }
            guard !Task.isCancelled else { return }
            if canPresent() { shown = next }
        }
    }

    /// SwiftUI đã đóng alert.
    public func hidden() { shown = nil }

    public func acknowledge() {
        shown = nil
        payments.dismissResult()
    }

    public func retry(_ failure: PurchaseFailure) async {
        shown = nil
        await payments.retryPurchase(failure)
    }

    public func cancel() {
        shown = nil
        payments.dismissFailure()
    }
}
