import Foundation
import PaymentDomain

struct SubscriptionDTO: Decodable {
    let planId: String
    let status: String
    let currentPeriodStart: Date
    let currentPeriodEnd: Date
    let graceEndsAt: Date?
    let nextPlanId: String?
    let cardLast4: String?
    let testMode: Bool

    var model: Subscription {
        Subscription(
            planId: planId, status: Subscription.Status(rawValue: status) ?? .unknown,
            currentPeriodStart: currentPeriodStart, currentPeriodEnd: currentPeriodEnd, graceEndsAt: graceEndsAt,
            nextPlanId: nextPlanId, cardLast4: cardLast4, testMode: testMode)
    }
}
