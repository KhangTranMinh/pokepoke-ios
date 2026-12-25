import Foundation

public struct ChatIntro: Equatable, Sendable {
    public let bubbles: [ChatBubble]
    public let suggestions: [String]
    /// Giá một câu được tính.
    public let creditCost: Int
    public let creditBalance: Int
    public init(bubbles: [ChatBubble], suggestions: [String], creditCost: Int, creditBalance: Int) {
        self.bubbles = bubbles
        self.suggestions = suggestions
        self.creditCost = creditCost
        self.creditBalance = creditBalance
    }
}
