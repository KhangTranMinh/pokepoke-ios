import Foundation

struct ChatbotIntroDTO: Decodable {
    let bubbles: [ChatbotBubbleDTO]
    let suggestions: [String]
    let creditCost: Int
    let creditBalance: Int
}
