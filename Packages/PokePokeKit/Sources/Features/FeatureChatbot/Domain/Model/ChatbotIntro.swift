import Foundation

public struct ChatbotIntro: Equatable, Sendable {
    public let bubbles: [ChatbotBubble]
    public let suggestions: [String]
    /// Giá một câu được tính.
    public let creditCost: Int
    public let creditBalance: Int
    public init(bubbles: [ChatbotBubble], suggestions: [String], creditCost: Int, creditBalance: Int) {
        self.bubbles = bubbles
        self.suggestions = suggestions
        self.creditCost = creditCost
        self.creditBalance = creditBalance
    }
}
