import Foundation

struct ChatbotReplyDTO: Decodable {
    let bubbles: [ChatbotBubbleDTO]
    let suggestions: [String]
    let actions: [String]
    let context: String
    let creditCost: Int
    let creditBalance: Int
}
