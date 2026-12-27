public struct PendingInAppAction: Codable, Equatable, Sendable {
    public let messageId: String
    public let action: InAppAction

    public init(messageId: String, action: InAppAction) {
        self.messageId = messageId
        self.action = action
    }
}
