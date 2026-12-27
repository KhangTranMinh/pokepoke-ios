import Foundation
import InAppMessageDomain
import Networking
import TestSupport
import Testing
import Types

@testable import InAppMessageData

private func makeRepository(_ transport: FakeTransport, store: InMemoryKeyValueStore = InMemoryKeyValueStore())
    -> InAppMessageRepositoryImpl
{
    let client = HTTPClient(
        baseURL: URL(fileURLWithPath: "/"), transport: transport, headers: { [:] }, token: { "abc" },
        onUnauthorized: { _ in }, errorRules: serverErrorRules())
    return InAppMessageRepositoryImpl(client: client, store: store)
}

/// Mẫu api.md §21.1 + tin template lạ, thiếu field, ảnh không phải https, phần tử không phải object.
private let sample = #"""
    { "items": [
      { "id": "0194a0b1-3c5d-7a10-8b1e-2f3a4b5c6d7e", "category": "promotion", "template": "popup",
        "title": "Hết credit rồi", "body": "Chơi quiz để kiếm thêm nhé.", "imageUrl": null,
        "buttonText": "Chơi quiz", "link": "quiz", "expiresAt": "2027-02-11T08:00:00Z" },
      { "id": "2", "template": "fullscreen", "title": "t", "body": "b", "buttonText": "g", "expiresAt": "2027-02-11T08:00:00Z" },
      { "id": "3", "template": "popup", "body": "b", "buttonText": "g", "expiresAt": "2027-02-11T08:00:00Z" },
      { "id": "4", "template": "banner", "title": "t", "body": "", "imageUrl": "http://example.test/a.png",
        "buttonText": "g", "link": null, "expiresAt": "2027-02-11T08:00:00Z" },
      "junk"
    ] }
    """#

@Suite("In-app repository (api.md §21)")
struct InAppMessageRepositoryTests {
    @Test("unknown templates and missing fields are ignored, the rest stays")
    func decoding() async throws {
        let transport = FakeTransport()
        transport.on("GET v1/me/inapp-messages", .json(status: 200, body: sample))
        let messages = try await makeRepository(transport).messages()
        #expect(messages.map(\.id) == ["0194a0b1-3c5d-7a10-8b1e-2f3a4b5c6d7e", "4"])
        #expect(messages[0].link == "quiz")
        #expect(messages[1].template == .banner)
        #expect(messages[1].imageURL == nil)
    }

    @Test("an action is posted to the message")
    func action() async throws {
        let transport = FakeTransport()
        transport.on("POST v1/me/inapp-messages/abc-1/actions", .json(status: 204, body: ""))
        try await makeRepository(transport).send(PendingInAppMessageAction(messageId: "abc-1", action: .clicked))
        let body = try #require(transport.requests.first?.httpBody)
        #expect(String(decoding: body, as: UTF8.self) == #"{"action":"clicked"}"#)
    }

    @Test("history is kept per user")
    func history() {
        let store = InMemoryKeyValueStore()
        let repository = makeRepository(FakeTransport(), store: store)
        var history = InAppMessageHistory()
        history.record(.shown, messageId: "1")
        history.record(.shown, messageId: "1")
        repository.saveHistory(history, userId: "u1")
        #expect(repository.history(userId: "u1") == history)
        #expect(history.outbox.count == 1)
        #expect(repository.history(userId: "u2") == InAppMessageHistory())
    }

    @Test("only the links of api.md §22 become URLs")
    func links() {
        for path in ["quiz", "rewards/cart", "me/subscription", "me/credit", "pokemon/25"] {
            #expect(InAppMessageLink.url(path, scheme: "pokepoke-dev")?.absoluteString == "pokepoke-dev://\(path)")
        }
        for path in [
            nil, "", "me/sessions", "store", "store/subscription", "pokemon/0", "pokemon/abc", "QUIZ", "quiz?x=1", "https://evil.test",
            "/quiz",
        ] {
            #expect(InAppMessageLink.url(path, scheme: "pokepoke-dev") == nil, "\(path ?? "nil")")
        }
    }
}
