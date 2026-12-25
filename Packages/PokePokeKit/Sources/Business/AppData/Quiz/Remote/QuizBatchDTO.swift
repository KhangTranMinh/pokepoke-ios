import Foundation

struct QuizBatchDTO: Decodable {
    struct Item: Decodable {
        struct Option: Decodable {
            let id: Int
            let name: String
        }
        let id: Int
        let imageUrl: URL
        let options: [Option]
        let attemptsLeft: Int
        let wrongOptionIds: [Int]
    }
    let items: [Item]
    let daily: QuizDailyDTO
    let emptyReason: String?
}
