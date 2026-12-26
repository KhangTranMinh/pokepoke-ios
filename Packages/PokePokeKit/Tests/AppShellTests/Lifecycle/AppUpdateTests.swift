import AppUpdateDomain
import Foundation
import Networking
import TestSupport
import Testing
import Types

@testable import AppShell

@Suite("Container version gate (api.md §12)")
@MainActor struct ContainerUpdateTests {
    @Test("startup check compares app-config with the running version")
    func startup() async throws {
        let info = AppUpdateInfo(minVersion: "0.2.0", latestVersion: nil, updateURL: nil)
        let container = try makeContainer(onboarded: true, loggedIn: true, appConfig: FakeAppConfigRepository(info))
        await container.lifecycle.checkForUpdate()
        #expect(container.update.isUpdateRequired)
        #expect(container.session.isLoggedIn)
    }

    @Test("426 from any request blocks the app and keeps the session")
    func upgradeRequired() async throws {
        let container = try makeContainer(onboarded: true, loggedIn: true)
        let handlers = HTTPClientHandlers()
        handlers.connect(to: container)
        let transport = FakeTransport()
        transport.on("GET v1/me", .json(status: 426, body: #"{"error":{"code":"update_required"}}"#))
        let client = HTTPClient(
            baseURL: container.config.baseURL, transport: transport, headers: { [:] }, token: { "abc" },
            onUnauthorized: { _ in }, errorRules: serverErrorRules(onUpdateRequired: { await handlers.updateRequired($0) }))
        _ = try? await client.send(HTTPRequest(.get, "v1/me"))
        #expect(container.update.isUpdateRequired)
        #expect(container.session.isLoggedIn)
    }

    @Test(
        "426 hands an https link to the update state and drops any other one",
        arguments: [
            ("https://example.com/app", URL(string: "https://example.com/app")),
            ("http://example.com/app", nil),
        ])
    func updateLink(text: String, expected: URL?) async throws {
        let container = try makeContainer(onboarded: true, loggedIn: true)
        let handlers = HTTPClientHandlers()
        handlers.connect(to: container)
        let transport = FakeTransport()
        transport.on("GET v1/me", .json(status: 426, body: #"{"error":{"code":"update_required","updateUrl":"\#(text)"}}"#))
        let client = HTTPClient(
            baseURL: container.config.baseURL, transport: transport, headers: { [:] }, token: { "abc" },
            onUnauthorized: { _ in }, errorRules: serverErrorRules(onUpdateRequired: { await handlers.updateRequired($0) }))
        _ = try? await client.send(HTTPRequest(.get, "v1/me"))
        #expect(container.update.isUpdateRequired)
        #expect(container.update.updateURL == expected)
    }
}
