import Foundation
import Localization
import PaymentDomain
import SwiftUI

let previewPlans = [
    SubscriptionPlan(id: SubscriptionPlan.monthly, priceVnd: 99000),
    SubscriptionPlan(id: SubscriptionPlan.yearly, priceVnd: 990000),
]

let previewBenefits = [
    PlanBenefit(key: .rewardDiscountPercent, platforms: ["android", "ios"], free: 0, monthly: 5, yearly: 10),
    PlanBenefit(key: .quizRetries, platforms: ["android", "ios"], free: 0, monthly: 1, yearly: 2),
    PlanBenefit(key: .themes, platforms: ["android"], free: 0, monthly: 3, yearly: -1),
    PlanBenefit(key: .appIcons, platforms: ["ios"], free: 0, monthly: 2, yearly: -1),
]

private func previewSubscription(
    _ status: Subscription.Status, plan: String = SubscriptionPlan.monthly, next: String? = nil, testMode: Bool = false
) -> Subscription {
    let start = Date(timeIntervalSince1970: 1_800_000_000)
    return Subscription(
        planId: plan, status: status, currentPeriodStart: start, currentPeriodEnd: start.addingTimeInterval(2_592_000),
        graceEndsAt: status == .pastDue ? start.addingTimeInterval(2_851_200) : nil, nextPlanId: next,
        cardLast4: "0103", testMode: testMode)
}

private func screen(_ subscription: Subscription?, payment: PaymentSectionsState = .init()) -> some View {
    NavigationStack {
        SubscriptionContent(
            state: .init(
                subscription: subscription,
                offers: PlanOffer.offers(plans: previewPlans, subscription: subscription), benefits: previewBenefits, payment: payment),
            actions: .init()
        )
        .navigationTitle(L10n.string("subscription_title"))
    }
}

#Preview("No plan") { screen(nil) }
#Preview("Active test mode dark") { screen(previewSubscription(.active, testMode: true)).preferredColorScheme(.dark) }
#Preview("Canceled") { screen(previewSubscription(.canceled)) }
#Preview("Past due large text") { screen(previewSubscription(.pastDue)).dynamicTypeSize(.accessibility3) }
#Preview("Expired") { screen(previewSubscription(.expired)) }
#Preview("Yearly changing to monthly") {
    screen(previewSubscription(.active, plan: SubscriptionPlan.yearly, next: SubscriptionPlan.monthly))
}
#Preview("Processing") { screen(nil, payment: .init(isProcessing: true, canPurchase: false)) }
