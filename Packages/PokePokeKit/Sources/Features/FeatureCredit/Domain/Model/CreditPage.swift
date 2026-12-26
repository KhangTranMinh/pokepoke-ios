import Foundation

public struct CreditPage: Equatable, Sendable {
    public let items: [CreditEntry]
    /// Chuỗi mờ, gửi lại nguyên văn; nil = hết.
    public let nextCursor: String?
    public init(items: [CreditEntry], nextCursor: String?) {
        self.items = items; self.nextCursor = nextCursor
    }
}
