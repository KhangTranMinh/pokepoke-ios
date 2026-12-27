import Foundation
import PaymentDomain
import Testing

@testable import FeaturePayment

private func subscription(_ status: Subscription.Status, plan: String, next: String? = nil) -> Subscription {
    Subscription(
        planId: plan, status: status, currentPeriodStart: .distantPast, currentPeriodEnd: .distantFuture,
        nextPlanId: next)
}

private typealias Action = PlanOffer.Action

@Suite("Plan offers (api.md §19.2 table)")
@MainActor struct PlanOfferTests {
    private func actions(_ subscription: Subscription?) -> [PlanOffer.Action] {
        PlanOffer.offers(
            plans: [SubscriptionPlan(id: "monthly", priceVnd: 1), SubscriptionPlan(id: "yearly", priceVnd: 2)],
            subscription: subscription
        ).map(\.action)
    }

    @Test("no plan or an expired one can subscribe to both")
    func noPlan() {
        #expect(actions(nil) == [.subscribe, .subscribe])
        #expect(actions(subscription(.expired, plan: "monthly")) == [.subscribe, .subscribe])
    }

    @Test("monthly can upgrade to yearly right away", arguments: [Subscription.Status.active, .canceled])
    func monthly(status: Subscription.Status) {
        #expect(actions(subscription(status, plan: "monthly")) == [.none, .upgrade])
    }

    @Test("yearly goes back to monthly at the end of the period", arguments: [Subscription.Status.active, .canceled])
    func yearly(status: Subscription.Status) {
        #expect(actions(subscription(status, plan: "yearly")) == [.changeAtPeriodEnd, .none])
        #expect(actions(subscription(status, plan: "yearly", next: "monthly")) == [.none, .none])
    }

    @Test("past due pays the owed plan, which is the next one when a change is waiting")
    func pastDue() {
        #expect(actions(subscription(.pastDue, plan: "monthly")) == [.payOwed, .upgrade])
        #expect(actions(subscription(.pastDue, plan: "yearly")) == [.changeAtPeriodEnd, .payOwed])
        #expect(actions(subscription(.pastDue, plan: "yearly", next: "monthly")) == [.payOwed, .changeAtPeriodEnd])
    }

    @Test("an unknown status offers nothing")
    func unknown() {
        #expect(actions(subscription(.unknown, plan: "monthly")) == [.none, .none])
    }
}
