import Foundation

struct ChatReplyDTO: Decodable {
    let bubbles: [ChatBubbleDTO]
    let suggestions: [String]
    let actions: [String]
    let context: String
    let creditCost: Int
    let creditBalance: Int
}
