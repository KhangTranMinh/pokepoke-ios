import Foundation
import Networking
import TestSupport
import Testing
import Types

@testable import ServerRules

@Test("403 feature_disabled reports the feature key and still throws")
func featureDisabledCallback() async throws {
    let transport = FakeTransport()
    transport.on(
        "POST v1/events",
        .json(status: 403, body: #"{"error":{"code":"feature_disabled","message":"x","feature":"event_tracking"}}"#))
    transport.on("GET v1/other", .json(status: 403, body: #"{"error":{"code":"reauth_failed"}}"#))
    let keys = CallRecorder<String?>()
    let client = HTTPClient(
        baseURL: try #require(URL(string: "https://example.com/")), transport: transport, headers: { [:] },
        token: { nil }, onUnauthorized: { _ in },
        errorRules: .server(onFeatureDisabled: { keys.record($0) }))
    await #expect(throws: AppError.server(status: 403, code: "feature_disabled")) {
        try await client.send(HTTPRequest(.post, "v1/events"))
    }
    _ = try? await client.send(HTTPRequest(.get, "v1/other"))
    #expect(keys.values == ["event_tracking"])
}

@Test("every request carries the installation id")
func installationIdHeader() {
    let headers = ClientHeaders.make(language: "en", deviceName: "iPhone", appVersion: "1.0.0", installationId: "abc")
    #expect(headers["X-Installation-Id"] == "abc")
}

@Test("X-Session-Id is sent only when there is a usage session")
func sessionIdHeader() {
    func headers(_ sessionId: String?) -> [String: String] {
        ClientHeaders.make(
            language: "en", deviceName: "iPhone", appVersion: "1.0.0", installationId: "abc", sessionId: sessionId)
    }
    #expect(headers("s-1")["X-Session-Id"] == "s-1")
    #expect(headers(nil)["X-Session-Id"] == nil)
}
