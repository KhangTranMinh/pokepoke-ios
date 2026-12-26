import Foundation
import Navigation
import TestSupport
import Testing
import Types

@testable import AppShell

/// Đếm số lần xin quyền / hỏi trạng thái.
final class FakeNotificationPermission: NotificationPermission {
    let requests = CallCounter()
    let authorized: Bool
    init(authorized: Bool = false) { self.authorized = authorized }
    func request() async { requests.increment() }
    func isAuthorized() async -> Bool { authorized }
}

@Suite("Xin quyền notification (navigation.md §3)")
@MainActor struct NotificationPermissionTests {
    @Test("asks once after onboarding, then never again")
    func asksOnlyOnce() async throws {
        let permission = FakeNotificationPermission()
        let container = try makeContainer(onboarded: true, loggedIn: false, permission: permission)
        await container.lifecycle.requestNotificationPermissionIfNeeded()
        await container.lifecycle.requestNotificationPermissionIfNeeded()
        #expect(permission.requests.value == 1)
    }

    @Test("does not ask before onboarding is completed, asks after finishing it")
    func notBeforeOnboarding() async throws {
        let permission = FakeNotificationPermission()
        let container = try makeContainer(onboarded: false, loggedIn: false, permission: permission)
        await container.lifecycle.requestNotificationPermissionIfNeeded()
        #expect(permission.requests.value == 0)
        #expect(!container.settings.notificationPermissionAsked)
        container.makeOnboardingViewModel().finish()
        await container.lifecycle.requestNotificationPermissionIfNeeded()
        #expect(permission.requests.value == 1)
    }

    @Test("the asked flag is set after the request and survives a new container on the same store")
    func flagPersists() async throws {
        let store = InMemoryKeyValueStore(["onboarding.completed": "true"])
        let first = FakeNotificationPermission()
        let container = try makeContainer(onboarded: true, loggedIn: false, permission: first, store: store)
        #expect(!container.settings.notificationPermissionAsked)
        await container.lifecycle.requestNotificationPermissionIfNeeded()
        #expect(container.settings.notificationPermissionAsked)

        let second = FakeNotificationPermission()
        let relaunched = try makeContainer(onboarded: true, loggedIn: false, permission: second, store: store)
        await relaunched.lifecycle.requestNotificationPermissionIfNeeded()
        #expect(second.requests.value == 0)
    }

    @Test("the asked flag is set even when the permission is not granted")
    func flagSetWhenDenied() async throws {
        let permission = FakeNotificationPermission(authorized: false)
        let container = try makeContainer(onboarded: true, loggedIn: false, permission: permission)
        await container.lifecycle.requestNotificationPermissionIfNeeded()
        #expect(container.settings.notificationPermissionAsked)
        #expect(await container.notificationPermission.isAuthorized() == false)
    }
}

@Suite("LinkOpener.openNotification")
@MainActor struct OpenNotificationTests {
    private func payload(type: String? = "random_pokemon", id: String? = "25") -> [String: String] {
        var fields = ["pokemonName": "pikachu", "imageUrl": "https://example.com/25.png"]
        fields["type"] = type
        fields["pokemonId"] = id
        return fields
    }

    @Test("valid payload, logged in: opens Details on the Home tab")
    func loggedIn() throws {
        let container = try makeContainer(onboarded: true, loggedIn: true)
        container.links.openNotification(payload())
        #expect(container.router.selectedTab == .home)
        #expect(container.router.homePath == [.details(pokemonId: 25)])
        #expect(!container.router.isLoginPresented)
    }

    @Test("valid payload, logged out: Login sheet first, Details after signing in, dismissing drops it")
    func loggedOut() async throws {
        let auth = FakeAuthRepository(session: nil)
        let container = try makeContainer(onboarded: true, loggedIn: false, auth: auth)
        container.links.openNotification(payload())
        #expect(container.router.isLoginPresented)
        #expect(container.router.homePath.isEmpty)
        container.router.loginDismissed()
        #expect(container.router.homePath.isEmpty)
    }

    @Test("unknown or missing type is ignored")
    func unknownType() throws {
        let container = try makeContainer(onboarded: true, loggedIn: true)
        container.links.openNotification(payload(type: "other"))
        container.links.openNotification(payload(type: nil))
        container.links.openNotification(payload(type: "RANDOM_POKEMON"))
        #expect(container.router.homePath.isEmpty)
        #expect(!container.router.isLoginPresented)
    }

    @Test("bad pokemonId is ignored", arguments: ["abc", "0", "-3", "2.5", "", " 25"])
    func badId(id: String) throws {
        let container = try makeContainer(onboarded: true, loggedIn: true)
        container.links.openNotification(payload(id: id))
        #expect(container.router.homePath.isEmpty)
    }

    @Test("missing pokemonId is ignored")
    func missingId() throws {
        let container = try makeContainer(onboarded: true, loggedIn: true)
        container.links.openNotification(payload(id: nil))
        #expect(container.router.homePath.isEmpty)
    }
}
