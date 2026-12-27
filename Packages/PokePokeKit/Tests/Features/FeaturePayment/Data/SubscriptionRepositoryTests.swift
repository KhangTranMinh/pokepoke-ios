import Foundation
import Networking
import PaymentDomain
import TestSupport
import Testing
import Types

@testable import PaymentData

private func makeRepository(_ transport: FakeTransport) -> PaymentRepositoryImpl {
    let client = HTTPClient(
        baseURL: URL(fileURLWithPath: "/").appending(path: ""), transport: transport, headers: { [:] }, token: { "abc" },
        onUnauthorized: { _ in }, errorRules: serverErrorRules())
    return PaymentRepositoryImpl(client: client, store: InMemoryKeyValueStore())
}

private func subscriptionJSON(status: String = "active", grace: String = "null", next: String = "null") -> String {
    #"""
    { "subscription": {
        "planId": "monthly", "status": "\#(status)",
        "currentPeriodStart": "2027-01-20T08:01:00Z", "currentPeriodEnd": "2027-02-20T08:01:00Z",
        "graceEndsAt": \#(grace), "nextPlanId": \#(next), "cardLast4": "0103", "testMode": true },
      "entitlements": { "rewardDiscountPercent": 5, "quizRetries": 1 } }
    """#
}

@Suite("Subscription repository (api.md §19.1, §19.3)")
struct SubscriptionRepositoryTests {
    @Test("reads plans and benefits; unknown plans, unknown keys and odd shapes are dropped")
    func catalog() async throws {
        let transport = FakeTransport()
        transport.on(
            "GET v1/payments/products",
            .json(
                status: 200,
                body: #"""
                    { "creditPacks": [],
                      "plans": [ { "id": "monthly", "period": "month", "priceVnd": 99000 },
                                 { "id": "weekly", "period": "week", "priceVnd": 1 },
                                 { "id": "yearly", "period": "year", "priceVnd": 990000 } ],
                      "benefits": [
                        { "key": "app_icons", "platforms": ["ios"], "values": { "free": 0, "monthly": 2, "yearly": -1 } },
                        { "key": "teleport", "platforms": ["ios"], "values": { "free": 0, "monthly": 1, "yearly": 1 } },
                        { "key": "something_new", "values": "soon" },
                        { "key": "themes", "platforms": ["android"], "values": { "free": 0, "monthly": 3, "yearly": -1 } } ] }
                    """#))
        let catalog = try await makeRepository(transport).catalog()
        #expect(catalog.plans.map(\.id) == ["monthly", "yearly"])
        #expect(catalog.benefits.map(\.key) == [.appIcons, .themes])
        #expect(catalog.benefits.map(\.isAvailableOnIOS) == [true, false])
        #expect(catalog.benefits.first?.yearly == PlanBenefit.all)
    }

    @Test(
        "reads the four states and keeps an unknown one apart",
        arguments: [
            ("active", Subscription.Status.active), ("canceled", .canceled), ("past_due", .pastDue),
            ("expired", .expired), ("paused", .unknown),
        ])
    func status(raw: String, expected: Subscription.Status) async throws {
        let transport = FakeTransport()
        transport.on(
            "GET v1/payments/subscription",
            .json(
                status: 200,
                body: subscriptionJSON(status: raw, grace: #""2027-02-23T08:01:00Z""#, next: #""yearly""#)))
        let subscription = try #require(try await makeRepository(transport).subscription())
        #expect(subscription.status == expected)
        #expect(subscription.planId == "monthly")
        #expect(subscription.nextPlanId == "yearly")
        #expect(subscription.cardLast4 == "0103")
        #expect(subscription.testMode)
        #expect(subscription.graceEndsAt != nil)
        #expect(subscription.currentPeriodEnd > subscription.currentPeriodStart)
    }

    @Test("never bought means no subscription")
    func none() async throws {
        let transport = FakeTransport()
        transport.on(
            "GET v1/payments/subscription",
            .json(
                status: 200,
                body: #"{ "subscription": null, "entitlements": { "rewardDiscountPercent": 0, "quizRetries": 0 } }"#))
        #expect(try await makeRepository(transport).subscription() == nil)
    }

    @Test("cancel and resume send no body; plan-change sends the plan")
    func actions() async throws {
        let transport = FakeTransport()
        transport.on("POST v1/payments/subscription/cancel", .json(status: 200, body: subscriptionJSON(status: "canceled")))
        transport.on("POST v1/payments/subscription/resume", .json(status: 200, body: subscriptionJSON()))
        transport.on("POST v1/payments/subscription/plan-change", .json(status: 200, body: subscriptionJSON()))
        let repository = makeRepository(transport)
        #expect(try await repository.cancelSubscription()?.status == .canceled)
        #expect(try await repository.resumeSubscription()?.status == .active)
        _ = try await repository.changePlan(to: "monthly")
        #expect(transport.requests.count == 3)
        #expect(transport.requests[0].httpBody == nil && transport.requests[1].httpBody == nil)
        let body = try #require(transport.requests[2].httpBody)
        #expect(try JSONSerialization.jsonObject(with: body) as? [String: String] == ["planId": "monthly"])
    }

    @Test("409 keeps the server code", arguments: ["no_active_subscription", "payment_required"])
    func conflict(code: String) async {
        let transport = FakeTransport()
        transport.on(
            "POST v1/payments/subscription/plan-change",
            .json(status: 409, body: #"{ "error": { "code": "\#(code)", "message": "x" } }"#))
        await #expect(throws: AppError.server(status: 409, code: code)) {
            try await makeRepository(transport).changePlan(to: "yearly")
        }
    }
}
