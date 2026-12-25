import AppCommon
import Core
import Domain
import Foundation
import Networking
import TestSupport
import Testing

@testable import AppData

private func makeRepository(_ transport: FakeTransport, store: InMemoryKeyValueStore = InMemoryKeyValueStore())
    -> CreditRepositoryImpl
{
    let client = HTTPClient(
        baseURL: URL(fileURLWithPath: "/").appending(path: ""), transport: transport, headers: { [:] }, token: { "abc" },
        onUnauthorized: { _ in }, errorRules: .backend())
    return CreditRepositoryImpl(client: client, store: store)
}

@Suite("Credit repository (api.md §14)")
struct CreditRepositoryTests {
    @Test("reads the balance from the api.md sample")
    func balance() async throws {
        let transport = FakeTransport()
        transport.on(
            "GET v1/me/credit", .json(status: 200, body: #"{ "balance": 20, "updatedAt": "2026-12-28T08:00:00Z" }"#))
        #expect(try await makeRepository(transport).balance() == 20)
        #expect(transport.requests.first?.value(forHTTPHeaderField: "Authorization") == "Bearer abc")
    }

    @Test("reads entries, maps an unknown reason to other and sends the cursor back unchanged")
    func entries() async throws {
        let transport = FakeTransport()
        transport.on(
            "GET v1/me/credit/entries",
            .json(
                status: 200,
                body: #"""
                    { "items": [
                        { "id": 42, "amount": 50, "balanceAfter": 70, "reason": "admin_adjust", "createdAt": "2026-12-28T09:00:00Z" },
                        { "id": 17, "amount": -1, "balanceAfter": 20, "reason": "from_the_future", "createdAt": "2026-12-28T08:00:00Z" }
                      ],
                      "nextCursor": "a+b/c=" }
                    """#))
        let repository = makeRepository(transport)
        let page = try await repository.entries(cursor: nil)
        #expect(page.items.map(\.reason) == [.adminAdjust, .other])
        #expect(page.items.map(\.amount) == [50, -1])
        #expect(page.nextCursor == "a+b/c=")
        _ = try await repository.entries(cursor: page.nextCursor)

        let queries = transport.requests.compactMap { $0.url?.query(percentEncoded: true) }
        #expect(queries.first == "limit=20")
        let sent = try #require(queries.last)
        #expect(sent.contains("%2B"))
        #expect(!sent.contains("+"))
        #expect(sent.removingPercentEncoding == "limit=20&cursor=a+b/c=")
    }

    @Test("the saved balance belongs to one user and can be cleared")
    func saved() {
        let store = InMemoryKeyValueStore()
        let repository = makeRepository(FakeTransport(), store: store)
        #expect(repository.savedBalance(userId: "u1") == nil)
        repository.saveBalance(35, userId: "u1")
        #expect(makeRepository(FakeTransport(), store: store).savedBalance(userId: "u1") == 35)
        #expect(repository.savedBalance(userId: "u2") == nil)
        repository.clearSavedBalance()
        #expect(store.string(CreditRepositoryImpl.savedKey) == nil)
    }
}
