import Foundation

public struct TransactionPage: Equatable, Sendable {
    public let items: [StoreTransaction]
    /// Chuỗi mờ, gửi lại nguyên văn; nil = hết.
    public let nextCursor: String?
    public init(items: [StoreTransaction], nextCursor: String?) {
        self.items = items; self.nextCursor = nextCursor
    }
}
