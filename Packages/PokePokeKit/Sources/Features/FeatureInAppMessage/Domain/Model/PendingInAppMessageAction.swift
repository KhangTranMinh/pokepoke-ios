public struct PendingInAppMessageAction: Codable, Equatable, Sendable {
    public let messageId: String
    public let action: InAppMessageAction

    public init(messageId: String, action: InAppMessageAction) {
        self.messageId = messageId
        self.action = action
    }
}
