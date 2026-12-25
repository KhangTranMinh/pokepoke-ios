import Foundation

struct QuizErrorDTO: Decodable {
    struct Inner: Decodable {
        let code: String?
        let resetsAt: Date?
    }
    let error: Inner
}
