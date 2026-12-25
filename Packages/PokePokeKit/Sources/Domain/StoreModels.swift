import Foundation

/// Gói nạp credit (api.md §19.1). Tên gói do client dịch.
public struct CreditPack: Equatable, Sendable, Identifiable {
    public let id: String
    public let credits: Int
    public let priceVnd: Int
    public init(id: String, credits: Int, priceVnd: Int) {
        self.id = id; self.credits = credits; self.priceVnd = priceVnd
    }
}

/// `GET v1/store`. Loại đang tắt cờ → danh sách rỗng. Gói subscription và quyền lợi thêm ở I32.
public struct StoreCatalog: Equatable, Sendable {
    public let creditPacks: [CreditPack]
    public init(creditPacks: [CreditPack]) { self.creditPacks = creditPacks }
}

/// Trạng thái thanh toán (api.md §19.2). Giá trị lạ → `.unknown`, coi như chưa có kết quả.
public enum PaymentStatus: String, Sendable {
    case pending, processing, succeeded, canceled, expired
    case unknown

    /// Chỉ ba trạng thái này dừng việc hỏi lại.
    public var isFinal: Bool { self == .succeeded || self == .canceled || self == .expired }
}

/// Lý do thu tiền bị từ chối (api.md §19.2, §19.4). Mã lạ → `.other`.
public enum PaymentFailure: String, CaseIterable, Sendable {
    case cardDeclined = "card_declined"
    case insufficientFunds = "insufficient_funds"
    case cardExpired = "card_expired"
    case otpFailed = "otp_failed"
    case other

    public init?(code: String?) {
        guard let code else { return nil }
        self = PaymentFailure(rawValue: code) ?? .other
    }
}

public struct Payment: Equatable, Sendable, Identifiable {
    public let id: String
    public let productId: String
    public let amountVnd: Int
    public let status: PaymentStatus
    public let lastFailure: PaymentFailure?
    /// Chỉ có khi nạp credit đã `succeeded`: số dư lúc hỏi.
    public let creditBalance: Int?
    public init(
        id: String, productId: String, amountVnd: Int, status: PaymentStatus, lastFailure: PaymentFailure? = nil,
        creditBalance: Int? = nil
    ) {
        self.id = id; self.productId = productId; self.amountVnd = amountVnd; self.status = status
        self.lastFailure = lastFailure; self.creditBalance = creditBalance
    }
}

/// Kết quả `POST v1/payments`: giao dịch và link trang thanh toán.
public struct PaymentCheckout: Equatable, Sendable {
    public let payment: Payment
    public let url: URL
    public init(payment: Payment, url: URL) {
        self.payment = payment; self.url = url
    }
}

/// Thanh toán chưa có kết quả, lưu trên máy để hỏi lại sau khi app bị tắt. Gắn với một user.
public struct PendingPayment: Equatable, Sendable, Codable {
    public let userId: String
    public let paymentId: String
    public let productId: String
    public let checkoutURL: URL
    public init(userId: String, paymentId: String, productId: String, checkoutURL: URL) {
        self.userId = userId; self.paymentId = paymentId; self.productId = productId; self.checkoutURL = checkoutURL
    }
}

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

public struct StoreTransaction: Equatable, Sendable, Identifiable {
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

public struct TransactionPage: Equatable, Sendable {
    public let items: [StoreTransaction]
    /// Chuỗi mờ, gửi lại nguyên văn; nil = hết.
    public let nextCursor: String?
    public init(items: [StoreTransaction], nextCursor: String?) {
        self.items = items; self.nextCursor = nextCursor
    }
}
