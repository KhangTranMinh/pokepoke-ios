import Foundation

struct ChatbotMessageBody: Encodable {
    let messageId: String
    let text: String
    let context: String
}
