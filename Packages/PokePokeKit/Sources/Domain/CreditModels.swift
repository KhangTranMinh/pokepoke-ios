import Foundation

/// Lý do của một dòng lịch sử credit (api.md §14.2). Giá trị lạ → `.other`.
public enum CreditReason: String, CaseIterable, Sendable {
    case welcome
    case adminAdjust = "admin_adjust"
    case quizCorrect = "quiz_correct"
    case quizRetryCorrect = "quiz_retry_correct"
    case chatQuestion = "chat_question"
    case rewardRedeem = "reward_redeem"
    case topup, refund
    case other
}

public struct CreditEntry: Equatable, Sendable, Identifiable {
    public let id: Int
    /// Dương là cộng, âm là trừ.
    public let amount: Int
    public let balanceAfter: Int
    public let reason: CreditReason
    public let createdAt: Date
    public init(id: Int, amount: Int, balanceAfter: Int, reason: CreditReason, createdAt: Date) {
        self.id = id; self.amount = amount; self.balanceAfter = balanceAfter; self.reason = reason
        self.createdAt = createdAt
    }
}

public struct CreditPage: Equatable, Sendable {
    public let items: [CreditEntry]
    /// Chuỗi mờ, gửi lại nguyên văn; nil = hết.
    public let nextCursor: String?
    public init(items: [CreditEntry], nextCursor: String?) {
        self.items = items; self.nextCursor = nextCursor
    }
}
