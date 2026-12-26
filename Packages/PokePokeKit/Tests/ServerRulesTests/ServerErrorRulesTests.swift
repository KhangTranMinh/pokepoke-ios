import Foundation
import Networking
import TestSupport
import Testing
import Types

@testable import ServerRules

private func backendClient(
    _ transport: FakeTransport, unauthorized: CallRecorder<String> = CallRecorder(),
    refreshed: CallRecorder<String> = CallRecorder()
) throws -> HTTPClient {
    HTTPClient(
        baseURL: try #require(URL(string: "https://example.com/")), transport: transport,
        headers: { ClientHeaders.make(language: "vi", deviceName: "iPhone 17 (Simulator)", appVersion: "1.2.3", installationId: "i") },
        token: { "abc" }, onUnauthorized: { unauthorized.record($0) },
        refresh: {
            refreshed.record($0)
            return .refreshed(accessToken: "new")
        }, errorRules: .server())
}

@Test("429 with a JSON error body maps to server error with the code")
func rateLimited() async throws {
    let transport = FakeTransport()
    transport.on("GET v1/pokemon", .json(status: 429, body: #"{"error":{"code":"rate_limited","message":"slow down"}}"#))
    let client = try backendClient(transport)
    await #expect(throws: AppError.server(status: 429, code: "rate_limited")) { try await client.send(HTTPRequest(.get, "v1/pokemon")) }
}

@Test("error body that is not JSON gives a nil code")
func nonJSONErrorBody() async throws {
    let transport = FakeTransport()
    transport.on("GET v1/pokemon", .json(status: 502, body: "<html>Bad Gateway</html>"))
    let client = try backendClient(transport)
    await #expect(throws: AppError.server(status: 502, code: nil)) { try await client.send(HTTPRequest(.get, "v1/pokemon")) }
}

@Test("the backend's token_expired code refreshes once and retries")
func backendTokenExpired() async throws {
    let transport = FakeTransport()
    transport.onSequence(
        "GET v1/me",
        [.json(status: 401, body: #"{"error":{"code":"token_expired"}}"#), .json(status: 200, body: "{}")])
    let unauthorized = CallRecorder<String>(), refreshed = CallRecorder<String>()
    let client = try backendClient(transport, unauthorized: unauthorized, refreshed: refreshed)
    try await client.send(HTTPRequest(.get, "v1/me"))
    #expect(refreshed.values == ["abc"])
    #expect(unauthorized.values.isEmpty)
    #expect(transport.requests.count == 2)
    #expect(transport.requests[0].value(forHTTPHeaderField: "X-Device-Name") == "iPhone 17 (Simulator)")
    #expect(transport.requests[0].value(forHTTPHeaderField: "Accept-Language") == "vi")
}

@Test("another 401 code does not refresh")
func backendUnauthorized() async throws {
    let transport = FakeTransport()
    transport.on("GET v1/me", .json(status: 401, body: #"{"error":{"code":"unauthorized","message":"x"}}"#))
    let unauthorized = CallRecorder<String>(), refreshed = CallRecorder<String>()
    let client = try backendClient(transport, unauthorized: unauthorized, refreshed: refreshed)
    await #expect(throws: AppError.server(status: 401, code: "unauthorized")) { try await client.send(HTTPRequest(.get, "v1/me")) }
    #expect(refreshed.values.isEmpty)
    #expect(unauthorized.values == ["abc"])
}
