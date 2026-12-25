import Foundation

/// Gói nạp credit (api.md §19.1). Tên gói do client dịch.
public struct CreditPack: Equatable, Sendable, Identifiable {
    public let id: String
    public let credits: Int
    public let priceVnd: Int
    public init(id: String, credits: Int, priceVnd: Int) {
        self.id = id; self.credits = credits; self.priceVnd = priceVnd
    }
}
