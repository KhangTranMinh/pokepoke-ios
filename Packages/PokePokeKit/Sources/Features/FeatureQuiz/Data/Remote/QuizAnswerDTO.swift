import AppData
import Foundation

struct QuizAnswerDTO: Decodable {
    let result: String
    let attemptsLeft: Int
    let correctOptionId: Int?
    let pokemon: PokemonItemDTO?
    let creditEarned: Int
    let creditBalance: Int
    let daily: QuizDailyDTO
}
