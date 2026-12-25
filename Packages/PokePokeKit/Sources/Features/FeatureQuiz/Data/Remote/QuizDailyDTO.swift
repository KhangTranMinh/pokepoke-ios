import Foundation
import QuizDomain

struct QuizDailyDTO: Decodable {
    let limit: Int
    let used: Int
    let resetsAt: Date
    var model: QuizDaily { QuizDaily(limit: limit, used: used, resetsAt: resetsAt) }
}
