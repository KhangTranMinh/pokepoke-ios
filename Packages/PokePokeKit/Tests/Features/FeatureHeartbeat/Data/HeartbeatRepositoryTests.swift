import Foundation
import HeartbeatDomain
import Storage
import TestSupport
import Testing
import Types

@testable import HeartbeatData
@testable import Networking

struct HeartbeatRepositoryTests {
    let transport = FakeTransport()
    let store = InMemoryKeyValueStore()

    func makeRepository(store: (any KeyValueStore)? = nil) throws -> HeartbeatRepositoryImpl {
        HeartbeatRepositoryImpl(client: try makeBackendClient(transport), store: store ?? self.store)
    }

    let info = HeartbeatDeviceInfo(
        flavor: "dev", appVersion: "0.1.0", buildNumber: 7, osVersion: "27.0",
        deviceModel: "iPhone 17 (Simulator)", locale: "vi", pushEnabled: true)

    @Test("send posts every field with platform ios")
    func send() async throws {
        transport.on("POST v1/heartbeat", .json(status: 204, body: ""))
        let repository = try makeRepository()
        try await repository.send(info, installationId: "abc")
        let request = try #require(transport.requests.first)
        #expect(request.httpMethod == "POST")
        #expect(request.url?.path == "/v1/heartbeat")
        let body = try #require(request.httpBody)
        let json = try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        #expect(json.count == 9)
        #expect(json["installationId"] as? String == "abc")
        #expect(json["platform"] as? String == "ios")
        #expect(json["flavor"] as? String == "dev")
        #expect(json["appVersion"] as? String == "0.1.0")
        #expect(json["buildNumber"] as? Int == 7)
        #expect(json["osVersion"] as? String == "27.0")
        #expect(json["deviceModel"] as? String == "iPhone 17 (Simulator)")
        #expect(json["locale"] as? String == "vi")
        #expect(json["pushEnabled"] as? Bool == true)
    }

    @Test("server error surfaces as AppError")
    func serverError() async throws {
        transport.on("POST v1/heartbeat", .json(status: 400, body: #"{"error":{"code":"invalid_body"}}"#))
        let repository = try makeRepository()
        await #expect(throws: AppError.server(status: 400, code: "invalid_body")) {
            try await repository.send(info, installationId: "abc")
        }
    }

    @Test("installation id is a lowercase UUID, generated once and stable")
    func installationId() async throws {
        let first = try await makeRepository().installationId()
        #expect(first == first.lowercased())
        #expect(UUID(uuidString: first) != nil)
        #expect(try await makeRepository().installationId() == first)  // instance mới, cùng store
        #expect(try await makeRepository().installationId() == first)
        #expect(try await makeRepository(store: InMemoryKeyValueStore()).installationId() != first)
    }

    @Test("last sent round-trips; nil when either key is missing")
    func lastSent() async throws {
        let repository = try makeRepository()
        #expect(await repository.lastSent() == nil)
        let record = HeartbeatRecord(sentAt: Date(timeIntervalSince1970: 1234.5), signature: "u1|en|true")
        await repository.saveLastSent(record)
        #expect(await repository.lastSent() == record)

        store.set(nil, "heartbeat.last_sent_signature")
        #expect(await repository.lastSent() == nil)
        await repository.saveLastSent(record)
        store.set(nil, "heartbeat.last_sent_at")
        #expect(await repository.lastSent() == nil)
    }

    @Test("a 401 on heartbeat never logs the user out", arguments: ["unauthorized", "token_expired"])
    func unauthorizedKeepsSession(code: String) async throws {
        transport.on("POST v1/heartbeat", .json(status: 401, body: #"{"error":{"code":"\#(code)"}}"#))
        let unauthorized = CallCounter()
        let client = HTTPClient(
            baseURL: try #require(URL(string: "https://example.com/")), transport: transport, headers: { [:] },
            token: { "abc" }, onUnauthorized: { _ in unauthorized.increment() }, errorRules: serverErrorRules())
        let repository = HeartbeatRepositoryImpl(client: client, store: store)
        await #expect(throws: AppError.server(status: 401, code: code)) {
            try await repository.send(info, installationId: "abc")
        }
        #expect(unauthorized.value == 0)
        #expect(transport.requests.count == 1)
    }
}
