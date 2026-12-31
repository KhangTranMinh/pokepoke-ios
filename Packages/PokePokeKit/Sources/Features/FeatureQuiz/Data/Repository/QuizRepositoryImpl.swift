import Foundation
import Networking
import QuizDomain
import Types

/// Quiz (docs backend). Không lưu gì trên máy.
public struct QuizRepositoryImpl: QuizRepository {
    static let batchSize = 10

    private let client: HTTPClient

    public init(client: HTTPClient) { self.client = client }

    public func random() async throws(AppError) -> QuizBatch {
        let query = [URLQueryItem(name: "limit", value: String(Self.batchSize))]
        let dto = try await client.send(HTTPRequest(.get, "v1/quizzes/random", query: query), as: QuizBatchDTO.self)
        let items = dto.items.map {
            Quiz(
                id: $0.id, imageURL: $0.imageUrl, options: $0.options.map { QuizOption(id: $0.id, name: $0.name) },
                attemptsLeft: $0.attemptsLeft, wrongOptionIds: Set($0.wrongOptionIds))
        }
        let reason: QuizEmptyReason? =
            switch dto.emptyReason {
            case "daily_limit": .dailyLimit
            case "no_quiz": .noQuiz
            default: nil
            }
        return QuizBatch(items: items, daily: dto.daily.model, emptyReason: reason)
    }

    public func answer(quizId: Int, optionId: Int) async throws(AppError) -> QuizAnswerOutcome {
        let body = try await appErrorOf { try JSONCoding.encoder.encode(["optionId": optionId]) }
        // sendRaw: `409 quiz_daily_limit` có `resetsAt` trong body lỗi.
        let response = try await client.sendRaw(HTTPRequest(.post, "v1/quizzes/\(quizId)/answer", body: body))
        if (200..<300).contains(response.status) {
            let dto = try await appErrorOf { try JSONCoding.decoder.decode(QuizAnswerDTO.self, from: response.body) }
            return .answered(Self.model(dto))
        }
        let error = (try? JSONCoding.decoder.decode(QuizErrorDTO.self, from: response.body))?.error
        switch (response.status, error?.code) {
        case (404, _), (409, "quiz_already_answered"), (400, "invalid_parameter"):
            return .unavailable
        case (409, "quiz_daily_limit"):
            if let resetsAt = error?.resetsAt { return .dailyLimit(resetsAt: resetsAt) }
        default:
            break
        }
        throw .server(status: response.status, code: error?.code)
    }

    private static func model(_ dto: QuizAnswerDTO) -> QuizAnswer {
        let verdict: QuizVerdict =
            switch dto.result {
            case "correct": .correct
            case "wrong_retry": .wrongRetry
            case "wrong": .wrong
            default: .unknown
            }
        return QuizAnswer(
            verdict: verdict, attemptsLeft: dto.attemptsLeft, correctOptionId: dto.correctOptionId,
            pokemon: dto.pokemon?.model, creditEarned: dto.creditEarned, creditBalance: dto.creditBalance,
            daily: dto.daily.model)
    }
}
