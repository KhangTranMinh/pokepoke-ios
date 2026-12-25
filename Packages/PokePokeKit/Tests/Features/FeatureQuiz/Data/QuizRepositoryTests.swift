import AppData
import Foundation
import Networking
import QuizDomain
import TestSupport
import Testing
import Types

@testable import QuizData

private func makeRepository(_ transport: FakeTransport) -> QuizRepositoryImpl {
    let client = HTTPClient(
        baseURL: URL(fileURLWithPath: "/").appending(path: ""), transport: transport, headers: { [:] }, token: { "abc" },
        onUnauthorized: { _ in }, errorRules: .backend())
    return QuizRepositoryImpl(client: client)
}

private let dailyJSON = #"{ "limit": 10, "used": 4, "resetsAt": "2026-12-28T17:00:00Z" }"#

private func answerTransport(_ status: Int, _ body: String) -> FakeTransport {
    let transport = FakeTransport()
    transport.on("POST v1/quizzes/101/answer", .json(status: status, body: body))
    return transport
}

private func errorBody(_ code: String, extra: String = "") -> String {
    #"{"error":{"code":"\#(code)","message":"m"\#(extra)}}"#
}

@Suite("Quiz repository (api.md §16)")
struct QuizRepositoryTests {
    @Test("reads the list from the api.md sample")
    func list() async throws {
        let transport = FakeTransport()
        transport.on(
            "GET v1/quizzes/random",
            .json(
                status: 200,
                body: #"""
                    { "items": [ { "id": 101, "imageUrl": "https://dev.pokepoke-khang.duckdns.org/images/quiz/3f9c.png",
                        "options": [ { "id": 1, "name": "raichu" }, { "id": 2, "name": "pikachu" } ],
                        "attemptsLeft": 1, "wrongOptionIds": [1] } ],
                      "daily": \#(dailyJSON), "emptyReason": null }
                    """#))
        let batch = try await makeRepository(transport).random()
        let quiz = try #require(batch.items.first)
        #expect(quiz.id == 101)
        #expect(quiz.options.map(\.name) == ["raichu", "pikachu"])
        #expect(quiz.wrongOptionIds == [1])
        #expect(batch.daily.used == 4)
        #expect(batch.emptyReason == nil)
        #expect(transport.requests.first?.url?.query() == "limit=10")
    }

    @Test(
        "maps the empty reason, an unknown one to nil",
        arguments: [
            ("daily_limit", QuizEmptyReason?.some(.dailyLimit)), ("no_quiz", .some(.noQuiz)), ("maintenance", nil),
        ])
    func emptyReason(raw: String, expected: QuizEmptyReason?) async throws {
        let transport = FakeTransport()
        transport.on(
            "GET v1/quizzes/random",
            .json(status: 200, body: #"{"items":[],"daily":\#(dailyJSON),"emptyReason":"\#(raw)"}"#))
        #expect(try await makeRepository(transport).random().emptyReason == expected)
    }

    @Test("sends the option and reads a correct answer")
    func correct() async throws {
        let transport = answerTransport(
            200,
            #"""
            { "result": "correct", "attemptsLeft": 0, "correctOptionId": 2,
              "pokemon": { "id": 25, "name": "pikachu", "imageUrl": "https://x.test/a.png",
                           "thumbnailUrl": "https://x.test/t.png", "types": ["electric"] },
              "creditEarned": 10, "creditBalance": 30, "daily": \#(dailyJSON) }
            """#)
        let outcome = try await makeRepository(transport).answer(quizId: 101, optionId: 2)
        guard case .answered(let answer) = outcome else {
            Issue.record("expected an answer")
            return
        }
        #expect(answer.verdict == .correct)
        #expect(answer.pokemon?.id == 25)
        #expect(answer.creditEarned == 10)
        #expect(answer.creditBalance == 30)
        let body = try #require(transport.requests.first?.httpBody)
        #expect(String(decoding: body, as: UTF8.self) == #"{"optionId":2}"#)
    }

    @Test(
        "reads wrong_retry and wrong, an unknown result does not fail",
        arguments: [("wrong_retry", QuizVerdict.wrongRetry), ("wrong", .wrong), ("bonus_round", .unknown)])
    func verdicts(raw: String, expected: QuizVerdict) async throws {
        let transport = answerTransport(
            200,
            #"""
            { "result": "\#(raw)", "attemptsLeft": 1, "correctOptionId": null, "pokemon": null,
              "creditEarned": 0, "creditBalance": 20, "daily": \#(dailyJSON) }
            """#)
        let outcome = try await makeRepository(transport).answer(quizId: 101, optionId: 1)
        guard case .answered(let answer) = outcome else {
            Issue.record("expected an answer")
            return
        }
        #expect(answer.verdict == expected)
        #expect(answer.pokemon == nil)
    }

    @Test(
        "404, already answered and a foreign option make the quiz unavailable",
        arguments: [(404, "not_found"), (409, "quiz_already_answered"), (400, "invalid_parameter")])
    func unavailable(status: Int, code: String) async throws {
        let repository = makeRepository(answerTransport(status, errorBody(code)))
        #expect(try await repository.answer(quizId: 101, optionId: 1) == .unavailable)
    }

    @Test("409 daily limit carries resetsAt")
    func dailyLimit() async throws {
        let repository = makeRepository(
            answerTransport(409, errorBody("quiz_daily_limit", extra: #","resetsAt":"2026-12-28T17:00:00Z""#)))
        let expected = try Date("2026-12-28T17:00:00Z", strategy: .iso8601)
        #expect(try await repository.answer(quizId: 101, optionId: 1) == .dailyLimit(resetsAt: expected))
    }

    @Test("other statuses and network failures throw")
    func failures() async {
        let server = makeRepository(answerTransport(503, errorBody("not_ready")))
        await #expect(throws: AppError.server(status: 503, code: "not_ready")) {
            try await server.answer(quizId: 101, optionId: 1)
        }
        let transport = FakeTransport()
        transport.on("POST v1/quizzes/101/answer", .failure(.notConnectedToInternet))
        await #expect(throws: AppError.noConnection) {
            try await makeRepository(transport).answer(quizId: 101, optionId: 1)
        }
    }
}
