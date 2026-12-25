import Core
import Foundation
import Networking
import TestSupport
import Testing

@testable import AppCommon

private func gateClient(_ transport: FakeTransport, updates: CallRecorder<URL?>, unauthorized: CallCounter) throws -> HTTPClient {
    HTTPClient(
        baseURL: try #require(URL(string: "https://example.com/")), transport: transport,
        headers: { ClientHeaders.make(language: "en", deviceName: "iPhone", appVersion: "0.1.0", installationId: "i") },
        token: { "abc" }, onUnauthorized: { _ in unauthorized.increment() },
        errorRules: .backend(onUpdateRequired: { updates.record($0) }))
}

@Test("every request carries the platform and app version, including ones without a token")
func versionHeaders() async throws {
    let transport = FakeTransport()
    transport.on("POST v1/auth/refresh", .json(status: 200, body: "{}"))
    transport.on("POST v1/heartbeat", .json(status: 204, body: ""))
    let client = try gateClient(transport, updates: CallRecorder(), unauthorized: CallCounter())
    try await client.send(HTTPRequest(.post, "v1/auth/refresh", sendsToken: false))
    try await client.send(HTTPRequest(.post, "v1/heartbeat"))
    #expect(transport.requests.count == 2)
    for request in transport.requests {
        #expect(request.value(forHTTPHeaderField: "X-App-Platform") == "ios")
        #expect(request.value(forHTTPHeaderField: "X-App-Version") == "0.1.0")
    }
}

@Test("426 update_required reports the update URL once, without retry or logout")
func updateRequired() async throws {
    let transport = FakeTransport()
    transport.on(
        "GET v1/me",
        .json(status: 426, body: #"{"error":{"code":"update_required","minVersion":"1.0.0","updateUrl":"https://example.com/app"}}"#))
    transport.on("GET v1/pokemon", .json(status: 426, body: #"{"error":{"code":"update_required","minVersion":"1.0.0"}}"#))
    let updates = CallRecorder<URL?>()
    let unauthorized = CallCounter()
    let client = try gateClient(transport, updates: updates, unauthorized: unauthorized)
    let expected = AppError.server(status: 426, code: "update_required")
    await #expect(throws: expected) { try await client.send(HTTPRequest(.get, "v1/me")) }
    await #expect(throws: expected) { try await client.send(HTTPRequest(.get, "v1/pokemon")) }
    #expect(updates.values == [URL(string: "https://example.com/app"), nil])
    #expect(transport.requests.count == 2)
    #expect(unauthorized.value == 0)
}

@Test("426 with another code does not gate the app")
func otherUpgradeRequired() async throws {
    let transport = FakeTransport()
    transport.on("GET v1/me", .json(status: 426, body: "{}"))
    let updates = CallRecorder<URL?>()
    let client = try gateClient(transport, updates: updates, unauthorized: CallCounter())
    await #expect(throws: AppError.server(status: 426, code: nil)) { try await client.send(HTTPRequest(.get, "v1/me")) }
    #expect(updates.values.isEmpty)
}

@Test("only https update URLs are accepted")
func updateURL() {
    #expect(UpdateURL.parse("https://example.com/a") == URL(string: "https://example.com/a"))
    #expect(UpdateURL.parse("http://example.com") == nil)
    #expect(UpdateURL.parse("javascript:alert(1)") == nil)
    #expect(UpdateURL.parse(nil) == nil)
}
