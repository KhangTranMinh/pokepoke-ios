import AppCommon
import Core
import Domain
import Foundation
import Networking
import TestSupport
import Testing

@testable import AppShell

@Suite("Container version gate (api.md §12)")
@MainActor struct ContainerUpdateTests {
    @Test("startup check compares app-config with the running version")
    func startup() async throws {
        let info = AppUpdateInfo(minVersion: "0.2.0", latestVersion: nil, updateURL: nil)
        let container = try makeContainer(onboarded: true, loggedIn: true, appConfig: FakeAppConfigRepository(info))
        await container.checkForUpdate()
        #expect(container.update.isUpdateRequired)
        #expect(container.session.isLoggedIn)
    }

    @Test("426 from any request blocks the app and keeps the session")
    func upgradeRequired() async throws {
        let container = try makeContainer(onboarded: true, loggedIn: true)
        let relay = UpdateRequiredRelay()
        let update = container.update
        relay.set { url in await update.requireUpdate(updateURL: url) }
        let transport = FakeTransport()
        transport.on("GET v1/me", .json(status: 426, body: #"{"error":{"code":"update_required"}}"#))
        let client = HTTPClient(
            baseURL: container.config.baseURL, transport: transport, headers: { [:] }, token: { "abc" },
            onUnauthorized: { _ in }, errorRules: .backend(onUpdateRequired: { await relay.notify($0) }))
        _ = try? await client.send(HTTPRequest(.get, "v1/me"))
        #expect(container.update.isUpdateRequired)
        #expect(container.session.isLoggedIn)
    }
}
