import Foundation

/// `GET v1/payments/products`. Loại đang tắt cờ → danh sách rỗng (`subscription` tắt: cả `plans` lẫn `benefits`).
public struct PaymentCatalog: Equatable, Sendable {
    public let creditPacks: [CreditPack]
    public let plans: [SubscriptionPlan]
    public let benefits: [PlanBenefit]
    public init(creditPacks: [CreditPack], plans: [SubscriptionPlan] = [], benefits: [PlanBenefit] = []) {
        self.creditPacks = creditPacks; self.plans = plans; self.benefits = benefits
    }
}
