import ChatbotDomain
import Synchronization
import Types

/// Không MainActor, như `FakeQuizRepository`.
public final class FakeChatbotRepository: ChatbotRepository {
    public struct Sent: Sendable, Equatable {
        public let messageId: String
        public let text: String
        public let context: String
        public init(_ messageId: String, _ text: String, _ context: String) {
            self.messageId = messageId
            self.text = text
            self.context = context
        }
    }
    private struct State {
        var intros: [(Result<ChatbotIntro, AppError>, Gate?)] = []
        var introLoads = 0
        var replies: [(Result<ChatbotReply, AppError>, Gate?)] = []
        var sent: [Sent] = []
    }
    private let state = Mutex(State())

    public init() {}

    /// Kết quả lần lượt của `intro` (cái cuối lặp lại). `gate` giữ lần gọi tương ứng "đang bay".
    public func enqueueIntro(_ result: Result<ChatbotIntro, AppError>, gate: Gate? = nil) {
        state.withLock { $0.intros.append((result, gate)) }
    }

    /// Như `enqueueIntro`, cho `send`.
    public func enqueueReply(_ result: Result<ChatbotReply, AppError>, gate: Gate? = nil) {
        state.withLock { $0.replies.append((result, gate)) }
    }

    public var introLoads: Int { state.withLock { $0.introLoads } }
    public var sent: [Sent] { state.withLock { $0.sent } }

    public func intro() async throws(AppError) -> ChatbotIntro {
        let (result, gate) = state.withLock { state -> (Result<ChatbotIntro, AppError>, Gate?) in
            let index = min(state.introLoads, state.intros.count - 1)
            state.introLoads += 1
            return index < 0 ? (.failure(.noConnection), nil) : state.intros[index]
        }
        await gate?.wait()
        return try result.get()
    }

    public func send(messageId: String, text: String, context: String) async throws(AppError) -> ChatbotReply {
        let (result, gate) = state.withLock { state -> (Result<ChatbotReply, AppError>, Gate?) in
            let index = min(state.sent.count, state.replies.count - 1)
            state.sent.append(Sent(messageId, text, context))
            return index < 0 ? (.failure(.noConnection), nil) : state.replies[index]
        }
        await gate?.wait()
        return try result.get()
    }
}
