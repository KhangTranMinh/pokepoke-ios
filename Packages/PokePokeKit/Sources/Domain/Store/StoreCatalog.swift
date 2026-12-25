import Foundation

/// `GET v1/store`. Loại đang tắt cờ → danh sách rỗng. Gói subscription và quyền lợi thêm ở I32.
public struct StoreCatalog: Equatable, Sendable {
    public let creditPacks: [CreditPack]
    public init(creditPacks: [CreditPack]) { self.creditPacks = creditPacks }
}
