import Foundation

/// Gói subscription của `GET v1/payments/products` (docs backend). Tên gói do client dịch theo `id`.
public struct SubscriptionPlan: Equatable, Sendable, Identifiable {
    public static let monthly = "monthly"
    public static let yearly = "yearly"

    public let id: String
    public let priceVnd: Int
    public init(id: String, priceVnd: Int) {
        self.id = id; self.priceVnd = priceVnd
    }
}
