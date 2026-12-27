import AppearanceDomain
import TestSupport
import Testing
import Types

@testable import AppShell

private let chosen = Appearance(selected: .init(iconId: "water"), effective: .init(iconId: "water"))

@Suite("App icon wiring (api.md §20)")
@MainActor struct AppIconLifecycleTests {
    private func container(_ switcher: FakeAppIconSwitcher, isOn: Bool = true, loggedIn: Bool = true) throws -> AppContainer {
        let repository = FakeAppearanceRepository()
        repository.enqueue(.success(chosen))
        return try makeContainer(
            onboarded: true, loggedIn: loggedIn,
            featureFlags: FakeFeatureFlagsRepository(cached: ["appearance": isOn]), appearance: repository,
            iconSwitcher: switcher)
    }

    private func wait(_ condition: () -> Bool) async {
        for _ in 0..<2000 where !condition() { try? await Task.sleep(for: .milliseconds(1)) }
    }

    @Test("the icon changes when the app is active, and signing out puts the default back")
    func activeThenSignOut() async throws {
        let switcher = FakeAppIconSwitcher()
        let container = try container(switcher)
        await container.appearance.refresh()
        #expect(switcher.calls.isEmpty)  // chưa active
        container.lifecycle.enterForeground()
        await wait { switcher.currentIconId == "water" }
        #expect(switcher.calls == [.water])
        await container.session.logout()
        await wait { switcher.currentIconId == nil }
        #expect(switcher.calls == [.water, nil])
    }

    @Test("with the flag off nothing is touched")
    func flagOff() async throws {
        let switcher = FakeAppIconSwitcher(currentIconId: "fire")
        let container = try container(switcher, isOn: false)
        container.lifecycle.enterForeground()
        await container.appearance.refresh()
        await container.appIcon.sync()
        #expect(switcher.calls.isEmpty)
    }

    @Test("alternate icon names follow the primary icon of the build")
    func names() {
        #expect(LiveAppIconSwitcher.name(of: .fire, primary: "AppIcon-Dev") == "AppIcon-Dev-Fire")
        #expect(LiveAppIconSwitcher.name(of: .dragon, primary: "AppIcon") == "AppIcon-Dragon")
    }
}
