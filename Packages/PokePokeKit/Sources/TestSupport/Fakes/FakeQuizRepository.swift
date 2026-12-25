import QuizDomain
import Synchronization
import Types

/// Không MainActor, như `FakeCreditRepository`.
public final class FakeQuizRepository: QuizRepository {
    public struct Answer: Sendable, Equatable {
        public let quizId: Int
        public let optionId: Int
        public init(_ quizId: Int, _ optionId: Int) {
            self.quizId = quizId
            self.optionId = optionId
        }
    }
    private struct State {
        var batches: [(Result<QuizBatch, AppError>, Gate?)] = []
        var loads = 0
        var outcomes: [(Result<QuizAnswerOutcome, AppError>, Gate?)] = []
        var answers: [Answer] = []
    }
    private let state = Mutex(State())

    public init() {}

    /// Kết quả lần lượt của `random` (cái cuối lặp lại). `gate` giữ lần gọi tương ứng "đang bay".
    public func enqueueBatch(_ result: Result<QuizBatch, AppError>, gate: Gate? = nil) {
        state.withLock { $0.batches.append((result, gate)) }
    }

    /// Như `enqueueBatch`, cho `answer`.
    public func enqueueAnswer(_ result: Result<QuizAnswerOutcome, AppError>, gate: Gate? = nil) {
        state.withLock { $0.outcomes.append((result, gate)) }
    }

    public var loads: Int { state.withLock { $0.loads } }
    public var answers: [Answer] { state.withLock { $0.answers } }

    public func random() async throws(AppError) -> QuizBatch {
        let (result, gate) = state.withLock { state -> (Result<QuizBatch, AppError>, Gate?) in
            let index = min(state.loads, state.batches.count - 1)
            state.loads += 1
            return index < 0 ? (.failure(.noConnection), nil) : state.batches[index]
        }
        await gate?.wait()
        return try result.get()
    }

    public func answer(quizId: Int, optionId: Int) async throws(AppError) -> QuizAnswerOutcome {
        let (result, gate) = state.withLock { state -> (Result<QuizAnswerOutcome, AppError>, Gate?) in
            let index = min(state.answers.count, state.outcomes.count - 1)
            state.answers.append(Answer(quizId, optionId))
            return index < 0 ? (.failure(.noConnection), nil) : state.outcomes[index]
        }
        await gate?.wait()
        return try result.get()
    }
}
