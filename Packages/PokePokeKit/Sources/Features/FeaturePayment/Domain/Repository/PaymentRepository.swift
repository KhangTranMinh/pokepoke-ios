import Types

/// Cửa hàng và thanh toán mô phỏng (docs backend). Cần đăng nhập.
public protocol PaymentRepository: Sendable {
    /// GET v1/payments/products.
    func catalog() async throws(AppError) -> PaymentCatalog
    /// POST v1/payments/orders. Gửi lại cùng `requestId` trả đúng giao dịch cũ.
    func createPayment(requestId: String, productId: String) async throws(AppError) -> PaymentCheckout
    /// GET v1/payments/orders/{id}. Không có (hoặc của user khác) → `.notFound`.
    func payment(id: String) async throws(AppError) -> Payment
    /// GET v1/payments/transactions (mới nhất trước). `cursor` = `nextCursor` của trang trước cùng `type`,
    /// nil = trang đầu.
    func transactions(type: TransactionFilter, cursor: String?) async throws(AppError) -> TransactionPage
    /// GET v1/payments/subscription; nil = chưa từng mua.
    func subscription() async throws(AppError) -> Subscription?
    /// Hủy gia hạn. Đang `past_due` thì hết ngay.
    func cancelSubscription() async throws(AppError) -> Subscription?
    /// Bật lại gia hạn khi đang `canceled`.
    func resumeSubscription() async throws(AppError) -> Subscription?
    /// Đổi gói từ kỳ sau; gửi gói hiện tại để bỏ thay đổi. Tháng → năm: 409 `payment_required`.
    func changePlan(to planId: String) async throws(AppError) -> Subscription?
    func savedPendingPayment() -> PendingPayment?
    func savePendingPayment(_ pending: PendingPayment)
    func clearPendingPayment()
}
