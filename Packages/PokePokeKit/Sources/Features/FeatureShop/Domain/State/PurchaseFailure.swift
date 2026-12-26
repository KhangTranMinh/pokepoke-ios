import Types

/// Lần bấm mua bị lỗi: `retryPurchase()` gửi lại đúng `requestId` này.
public struct PurchaseFailure: Equatable, Sendable {
    public let requestId: String
    public let productId: String
    public let error: AppError
}
