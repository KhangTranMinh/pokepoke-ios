import Foundation
import Networking
import PaymentDomain
import TestSupport
import Testing
import Types

@testable import PaymentData

private func makeRepository(_ transport: FakeTransport, store: InMemoryKeyValueStore = InMemoryKeyValueStore())
    -> PaymentRepositoryImpl
{
    let client = HTTPClient(
        baseURL: URL(fileURLWithPath: "/").appending(path: ""), transport: transport, headers: { [:] }, token: { "abc" },
        onUnauthorized: { _ in }, errorRules: serverErrorRules())
    return PaymentRepositoryImpl(client: client, store: store)
}

private func paymentJSON(status: String = "pending", failure: String = "null", balance: String = "null") -> String {
    #"""
    { "id": "0193f1c2", "productId": "credit_100", "amountVnd": 10000, "status": "\#(status)",
      "lastFailureCode": \#(failure), "creditBalance": \#(balance),
      "createdAt": "2027-01-20T08:00:00Z", "expiresAt": "2027-01-20T08:15:00Z" }
    """#
}

@Suite("Payment repository (api.md §19)")
struct PaymentRepositoryTests {
    @Test("reads the credit packs from the api.md sample")
    func catalog() async throws {
        let transport = FakeTransport()
        transport.on(
            "GET v1/payments/products",
            .json(
                status: 200,
                body: #"""
                    { "creditPacks": [ { "id": "credit_100", "credits": 100, "priceVnd": 10000 } ],
                      "plans": [ { "id": "monthly", "period": "month", "priceVnd": 99000 } ],
                      "benefits": [ { "key": "themes", "platforms": ["ios"], "values": { "free": 0, "monthly": 3, "yearly": -1 } } ] }
                    """#))
        #expect(
            try await makeRepository(transport).catalog().creditPacks == [
                CreditPack(id: "credit_100", credits: 100, priceVnd: 10000)
            ])
    }

    @Test("creating a payment sends the requestId and product, never a price", arguments: [201, 200])
    func create(status: Int) async throws {
        let transport = FakeTransport()
        transport.on(
            "POST v1/payments/orders",
            .json(
                status: status,
                body: #"{ "payment": \#(paymentJSON()), "checkoutUrl": "https://dev.example/pay/Jk3v" }"#))
        let created = try await makeRepository(transport).createPayment(requestId: "r-1", productId: "credit_100")
        #expect(created.url.absoluteString == "https://dev.example/pay/Jk3v")
        #expect(created.payment.status == .pending)
        let body = try #require(transport.requests.first?.httpBody)
        #expect(
            try JSONSerialization.jsonObject(with: body) as? [String: String]
                == ["requestId": "r-1", "productId": "credit_100"])
    }

    @Test("a checkout link that is not http(s) is rejected")
    func badLink() async {
        let transport = FakeTransport()
        transport.on(
            "POST v1/payments/orders",
            .json(status: 201, body: #"{ "payment": \#(paymentJSON()), "checkoutUrl": "pokepoke://pay" }"#))
        await #expect(throws: AppError.invalidData) {
            try await makeRepository(transport).createPayment(requestId: "r", productId: "credit_100")
        }
    }

    @Test("reads status, failure code and balance; unknown values are kept apart")
    func payment() async throws {
        let transport = FakeTransport()
        transport.onSequence(
            "GET v1/payments/orders/0193f1c2",
            [
                .json(status: 200, body: #"{ "payment": \#(paymentJSON(failure: #""card_declined""#)) }"#),
                .json(status: 200, body: #"{ "payment": \#(paymentJSON(status: "succeeded", balance: "120")) }"#),
                .json(status: 200, body: #"{ "payment": \#(paymentJSON(status: "held", failure: #""new""#)) }"#),
                .json(status: 404, body: #"{ "error": { "code": "not_found" } }"#),
            ])
        let repository = makeRepository(transport)
        let pending = try await repository.payment(id: "0193f1c2")
        #expect(pending.lastFailure == .cardDeclined)
        #expect(!pending.status.isFinal)
        #expect(try await repository.payment(id: "0193f1c2").creditBalance == 120)
        let unknown = try await repository.payment(id: "0193f1c2")
        #expect(unknown.status == .unknown && !unknown.status.isFinal && unknown.lastFailure == .other)
        await #expect(throws: AppError.notFound) { try await repository.payment(id: "0193f1c2") }
    }

    @Test("reads transactions: renewal, failed top-up, refund, unknown kind; sends the cursor back")
    func transactions() async throws {
        let transport = FakeTransport()
        transport.on(
            "GET v1/payments/transactions",
            .json(
                status: 200,
                body: #"""
                    { "items": [
                      { "id": "a", "kind": "subscription_renewal", "productId": "monthly", "amountVnd": 99000,
                        "status": "failed", "failureCode": "insufficient_funds", "cardLast4": "0806", "credits": null,
                        "periodStart": "2027-02-20T08:01:00Z", "periodEnd": "2027-03-20T08:01:00Z",
                        "createdAt": "2027-02-20T08:01:05Z" },
                      { "id": "b", "kind": "refund", "productId": "credit_300", "amountVnd": -25000,
                        "status": "succeeded", "failureCode": null, "cardLast4": "0103", "credits": -300,
                        "periodStart": null, "periodEnd": null, "createdAt": "2027-01-20T08:01:05Z" },
                      { "id": "c", "kind": "gift", "productId": "credit_300", "amountVnd": 25000,
                        "status": "failed", "failureCode": "card_expired", "cardLast4": "0103", "credits": 300,
                        "periodStart": null, "periodEnd": null, "createdAt": "2027-01-20T08:00:05Z" }
                    ], "nextCursor": "x+y=" }
                    """#))
        let repository = makeRepository(transport)
        let page = try await repository.transactions(type: .subscription, cursor: nil)
        #expect(page.items.map(\.kind) == [.subscriptionRenewal, .refund, .other])
        #expect(page.items.map(\.failure) == [.insufficientFunds, nil, .cardExpired])
        #expect(page.items.map(\.creditChange) == [nil, -300, nil])
        #expect(page.items[0].periodEnd != nil)
        _ = try await repository.transactions(type: .subscription, cursor: page.nextCursor)
        let queries = transport.requests.compactMap { $0.url?.query(percentEncoded: true) }
        #expect(queries.first == "type=subscription&limit=20")
        #expect(queries.last?.removingPercentEncoding == "type=subscription&limit=20&cursor=x+y=")
    }

    @Test("the pending payment survives a new repository and can be cleared")
    func pending() throws {
        let store = InMemoryKeyValueStore()
        let pending = PendingPayment(
            userId: "u1", paymentId: "p1", productId: "credit_100",
            checkoutURL: try #require(URL(string: "https://dev.example/pay/x")))
        makeRepository(FakeTransport(), store: store).savePendingPayment(pending)
        let again = makeRepository(FakeTransport(), store: store)
        #expect(again.savedPendingPayment() == pending)
        again.clearPendingPayment()
        #expect(again.savedPendingPayment() == nil)
    }
}
