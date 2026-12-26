import Foundation
import HeartbeatDomain
import Localization
import TestSupport
import Testing
import Types

@testable import AppShell

@Suite("Heartbeat (api.md §11)")
@MainActor struct ContainerHeartbeatTests {
    @Test("sends device info, locale and push permission with the signed-in user")
    func sendsInfo() async throws {
        let repository = FakeHeartbeatRepository()
        let container = try makeContainer(
            onboarded: true, loggedIn: true,
            permission: FakeNotificationPermission(authorized: true), heartbeat: repository)
        await container.session.start()
        await container.lifecycle.sendHeartbeatIfNeeded()
        let sent = try #require(repository.sent.first)
        #expect(
            sent.info
                == HeartbeatDeviceInfo(
                    flavor: "dev", appVersion: "0.1.0", buildNumber: 1, osVersion: "27.0",
                    deviceModel: "iPhone 17 (Simulator)", locale: L10n.language, pushEnabled: true))
        #expect(repository.saved.first?.signature == "u1|\(L10n.language)|true")
    }

    @Test("a second call within 15 minutes is skipped, a user change sends again")
    func userChange() async throws {
        let repository = FakeHeartbeatRepository()
        let auth = FakeAuthRepository(session: Fixtures.session("u1"))
        let container = try makeContainer(onboarded: true, loggedIn: true, auth: auth, heartbeat: repository)
        await container.lifecycle.sendHeartbeatIfNeeded()
        await container.lifecycle.sendHeartbeatIfNeeded()
        #expect(repository.sent.count == 1)
        #expect(repository.saved.first?.signature.hasSuffix("|false") == true)  // chưa cấp quyền
        await container.session.logout()
        await container.lifecycle.sendHeartbeatIfNeeded()
        #expect(repository.sent.count == 2)
        #expect(repository.saved.last?.signature.hasPrefix("null|") == true)
    }
}
