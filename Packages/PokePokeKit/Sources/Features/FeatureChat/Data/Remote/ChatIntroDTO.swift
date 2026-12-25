import Foundation

struct ChatIntroDTO: Decodable {
    let bubbles: [ChatBubbleDTO]
    let suggestions: [String]
    let creditCost: Int
    let creditBalance: Int
}
