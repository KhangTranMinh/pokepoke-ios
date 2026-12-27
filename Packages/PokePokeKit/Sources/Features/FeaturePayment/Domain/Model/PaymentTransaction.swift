import Foundation

/// Loại dòng lịch sử giao dịch (api.md §19.4). Giá trị lạ → `.other`.
public enum TransactionKind: String, CaseIterable, Sendable {
    case topup
    case subscriptionPurchase = "subscription_purchase"
    case subscriptionRenewal = "subscription_renewal"
    case refund
    case other
}

public enum TransactionStatus: String, Sendable {
    case succeeded, failed
    case unknown
}

public struct PaymentTransaction: Equatable, Sendable, Identifiable {
    public let id: String
    public let kind: TransactionKind
    public let productId: String
    /// Âm ở dòng hoàn tiền.
    public let amountVnd: Int
    public let status: TransactionStatus
    public let failure: PaymentFailure?
    public let cardLast4: String?
    /// Credit dòng này cộng / trừ. Dòng nạp `failed` vẫn mang số của gói (chưa cộng) → dùng `creditChange`.
    public let credits: Int?
    public let periodStart: Date?
    public let periodEnd: Date?
    public let createdAt: Date

    /// Credit thật sự đã đổi; nil = không đổi.
    public var creditChange: Int? { status == .succeeded ? credits : nil }

    public init(
        id: String, kind: TransactionKind, productId: String, amountVnd: Int, status: TransactionStatus,
        failure: PaymentFailure? = nil, cardLast4: String? = nil, credits: Int? = nil, periodStart: Date? = nil,
        periodEnd: Date? = nil, createdAt: Date
    ) {
        self.id = id; self.kind = kind; self.productId = productId; self.amountVnd = amountVnd; self.status = status
        self.failure = failure; self.cardLast4 = cardLast4; self.credits = credits; self.periodStart = periodStart
        self.periodEnd = periodEnd; self.createdAt = createdAt
    }
}
