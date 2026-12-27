/// Lưu trên máy theo user: id đã hiện (không hiện lại) và hành động chưa gửi được.
public struct InAppMessageHistory: Codable, Equatable, Sendable {
    /// Server chỉ giữ tin còn hạn; giữ từng này là đủ.
    public static let limit = 100

    public private(set) var shownIds: [String]
    public private(set) var outbox: [PendingInAppMessageAction]

    public init(shownIds: [String] = [], outbox: [PendingInAppMessageAction] = []) {
        self.shownIds = shownIds
        self.outbox = outbox
    }

    /// Ghi một hành động; đã chờ gửi rồi thì thôi.
    public mutating func record(_ action: InAppMessageAction, messageId: String) {
        if action == .shown, !shownIds.contains(messageId) { shownIds = Array((shownIds + [messageId]).suffix(Self.limit)) }
        let pending = PendingInAppMessageAction(messageId: messageId, action: action)
        if !outbox.contains(pending) { outbox = Array((outbox + [pending]).suffix(Self.limit)) }
    }

    public mutating func remove(_ pending: PendingInAppMessageAction) {
        outbox.removeAll { $0 == pending }
    }
}
