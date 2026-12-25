import Foundation

public struct ChatReply: Equatable, Sendable {
    public let bubbles: [ChatBubble]
    public let suggestions: [String]
    public let actions: [ChatAction]
    /// Chuỗi mờ, gửi lại nguyên văn với câu tiếp theo.
    public let context: String
    public let creditCost: Int
    public let creditBalance: Int
    public init(
        bubbles: [ChatBubble], suggestions: [String], actions: [ChatAction], context: String, creditCost: Int,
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
