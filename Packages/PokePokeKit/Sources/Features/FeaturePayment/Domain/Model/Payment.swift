import Foundation

/// Trạng thái thanh toán (api.md §19.2). Giá trị lạ → `.unknown`, coi như chưa có kết quả.
public enum PaymentStatus: String, Sendable {
    case pending, processing, succeeded, canceled, expired
    case unknown

    /// Chỉ ba trạng thái này dừng việc hỏi lại.
    public var isFinal: Bool { self == .succeeded || self == .canceled || self == .expired }
}

public struct Payment: Equatable, Sendable, Identifiable {
    public let id: String
    public let productId: String
    public let amountVnd: Int
    public let status: PaymentStatus
    /// Chỉ có khi nạp credit đã `succeeded`: số dư lúc hỏi.
    public let creditBalance: Int?
    public init(
        id: String, productId: String, amountVnd: Int, status: PaymentStatus,
        creditBalance: Int? = nil
    ) {
        self.id = id; self.productId = productId; self.amountVnd = amountVnd; self.status = status
        self.creditBalance = creditBalance
    }

    /// Mua gói (màn Gói); còn lại là nạp credit (trang Credit).
    public var isPlan: Bool { [SubscriptionPlan.monthly, SubscriptionPlan.yearly].contains(productId) }
}
