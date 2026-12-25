import Foundation

public struct HeartbeatRecord: Equatable, Sendable {
    public let sentAt: Date
    public let signature: String
    public init(sentAt: Date, signature: String) { self.sentAt = sentAt; self.signature = signature }
}
