import Types

/// Chatbot (docs backend). Server không lưu hội thoại, máy cũng không.
public protocol ChatbotRepository: Sendable {
    func intro() async throws(AppError) -> ChatbotIntro
    /// `messageId`: UUID 36 ký tự của câu hỏi; gửi lại thì dùng đúng mã cũ.
    func send(messageId: String, text: String, context: String) async throws(AppError) -> ChatbotReply
}
