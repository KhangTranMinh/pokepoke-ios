import Types

/// Lần bấm mua bị lỗi: `retryPurchase()` gửi lại đúng `requestId` này.
public struct PurchaseFailure: Equatable, Sendable {
    public let requestId: String
    public let productId: String
    public let error: AppError
    /// Đã có gói này (api.md §19.2): gửi lại cũng vẫn 409.
    public var canRetry: Bool { error != .server(status: 409, code: "subscription_exists") }
}
