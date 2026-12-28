import Foundation

public struct ChatbotReply: Equatable, Sendable {
    public let bubbles: [ChatbotBubble]
    public let suggestions: [String]
    public let actions: [ChatbotAction]
    /// Chuỗi mờ, gửi lại nguyên văn với câu tiếp theo.
    public let context: String
    public let creditCost: Int
    public let creditBalance: Int
    public init(
        bubbles: [ChatbotBubble], suggestions: [String], actions: [ChatbotAction], context: String, creditCost: Int,
        creditBalance: Int
    ) {
        self.bubbles = bubbles
        self.suggestions = suggestions
        self.actions = actions
        self.context = context
        self.creditCost = creditCost
        self.creditBalance = creditBalance
    }
}
