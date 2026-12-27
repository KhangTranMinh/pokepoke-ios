import Foundation
import PokemonDomain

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
