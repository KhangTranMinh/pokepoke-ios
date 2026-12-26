import Types

/// Cửa hàng và thanh toán mô phỏng (api.md §19). Cần đăng nhập.
public protocol ShopRepository: Sendable {
    /// GET v1/store.
    func catalog() async throws(AppError) -> ShopCatalog
    /// POST v1/payments. Gửi lại cùng `requestId` trả đúng giao dịch cũ.
    func createPayment(requestId: String, productId: String) async throws(AppError) -> PaymentCheckout
    /// GET v1/payments/{id}. Không có (hoặc của user khác) → `.notFound`.
    func payment(id: String) async throws(AppError) -> Payment
    /// GET v1/me/transactions (mới nhất trước). `cursor` = `nextCursor` của trang trước, nil = trang đầu.
    func transactions(cursor: String?) async throws(AppError) -> TransactionPage
    func savedPendingPayment() -> PendingPayment?
    func savePendingPayment(_ pending: PendingPayment)
    func clearPendingPayment()
}
