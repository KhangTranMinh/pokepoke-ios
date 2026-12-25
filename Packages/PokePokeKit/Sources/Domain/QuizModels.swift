import Foundation

/// Quiz "Pokémon nào đây?" (api.md §16). Response không chứa đáp án cho tới khi quiz xong.
public struct Quiz: Equatable, Sendable, Identifiable {
    public let id: Int
    /// Ảnh bóng đen; tên file là chuỗi ngẫu nhiên.
    public let imageURL: URL
    public let options: [QuizOption]
    public let attemptsLeft: Int
    /// Lựa chọn đã thử và sai: khóa sẵn.
    public let wrongOptionIds: Set<Int>
    public init(id: Int, imageURL: URL, options: [QuizOption], attemptsLeft: Int, wrongOptionIds: Set<Int> = []) {
        self.id = id; self.imageURL = imageURL; self.options = options; self.attemptsLeft = attemptsLeft
        self.wrongOptionIds = wrongOptionIds
    }
}

public struct QuizOption: Equatable, Sendable, Identifiable {
    public let id: Int
    public let name: String  // key API, hiển thị qua PokemonFormat.displayName
    public init(id: Int, name: String) { self.id = id; self.name = name }
}

/// Lượt trong ngày, do server quyết; `used` có thể lớn hơn `limit`.
public struct QuizDaily: Equatable, Sendable {
    public let limit: Int
    public let used: Int
    public let resetsAt: Date
    public init(limit: Int, used: Int, resetsAt: Date) { self.limit = limit; self.used = used; self.resetsAt = resetsAt }
}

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

public enum QuizVerdict: Equatable, Sendable {
    case correct
    case wrongRetry  // sai, còn lượt: chưa lộ đáp án
    case wrong  // sai, hết lượt
    case unknown
}

public struct QuizAnswer: Equatable, Sendable {
    public let verdict: QuizVerdict
    public let attemptsLeft: Int
    /// nil khi chưa lộ đáp án.
    public let correctOptionId: Int?
    public let pokemon: PokemonSummary?
    public let creditEarned: Int
    /// Số dư HIỆN TẠI (không tự cộng `creditEarned`).
    public let creditBalance: Int
    public let daily: QuizDaily
    public init(
        verdict: QuizVerdict, attemptsLeft: Int, correctOptionId: Int?, pokemon: PokemonSummary?,
        creditEarned: Int, creditBalance: Int, daily: QuizDaily
    ) {
        self.verdict = verdict; self.attemptsLeft = attemptsLeft; self.correctOptionId = correctOptionId
        self.pokemon = pokemon; self.creditEarned = creditEarned; self.creditBalance = creditBalance
        self.daily = daily
    }
}

/// Kết quả gửi câu trả lời. Không phải lỗi: quiz không còn làm được và hết lượt ngày.
public enum QuizAnswerOutcome: Equatable, Sendable {
    case answered(QuizAnswer)
    /// Quiz bị tắt, đã xong với lựa chọn khác, hoặc lựa chọn không còn thuộc quiz: bỏ, sang câu sau.
    case unavailable
    case dailyLimit(resetsAt: Date)
}
