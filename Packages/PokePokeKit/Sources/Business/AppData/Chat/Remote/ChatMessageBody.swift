import Foundation

struct ChatMessageBody: Encodable {
    let messageId: String
    let text: String
    let context: String
}
