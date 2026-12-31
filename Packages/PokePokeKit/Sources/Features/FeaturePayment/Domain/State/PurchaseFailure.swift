import Types

/// Lần bấm mua bị lỗi: `retryPurchase(_:)` gửi lại đúng `requestId` này.
public struct PurchaseFailure: Equatable, Sendable {
    public let requestId: String
    public let productId: String
    public let error: AppError
    public let credits: Int?
    public init(requestId: String, productId: String, error: AppError, credits: Int? = nil) {
        self.requestId = requestId; self.productId = productId; self.error = error; self.credits = credits
    }
    /// Đã có gói này (docs backend): gửi lại cũng vẫn 409.
    public var canRetry: Bool { error != .server(status: 409, code: "subscription_exists") }
}
