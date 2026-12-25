import Foundation

/// Kết quả gửi câu trả lời. Không phải lỗi: quiz không còn làm được và hết lượt ngày.
public enum QuizAnswerOutcome: Equatable, Sendable {
    case answered(QuizAnswer)
    /// Quiz bị tắt, đã xong với lựa chọn khác, hoặc lựa chọn không còn thuộc quiz: bỏ, sang câu sau.
    case unavailable
    case dailyLimit(resetsAt: Date)
}
