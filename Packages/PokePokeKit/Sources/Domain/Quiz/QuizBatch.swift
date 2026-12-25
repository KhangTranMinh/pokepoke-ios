import Foundation

/// Vì sao danh sách rỗng.
public enum QuizEmptyReason: Equatable, Sendable { case dailyLimit, noQuiz }

public struct QuizBatch: Equatable, Sendable {
    public let items: [Quiz]
    public let daily: QuizDaily
    /// nil khi có `items`, hoặc server trả giá trị app chưa biết.
    public let emptyReason: QuizEmptyReason?
    public init(items: [Quiz], daily: QuizDaily, emptyReason: QuizEmptyReason? = nil) {
        self.items = items; self.daily = daily; self.emptyReason = emptyReason
    }
}
