import Types

/// Chatbot (api.md §17). Server không lưu hội thoại, máy cũng không.
public protocol ChatRepository: Sendable {
    func intro() async throws(AppError) -> ChatIntro
    /// `messageId`: UUID 36 ký tự của câu hỏi; gửi lại thì dùng đúng mã cũ.
    func send(messageId: String, text: String, context: String) async throws(AppError) -> ChatReply
}
