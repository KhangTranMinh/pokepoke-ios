import AnalyticsDomain
import Foundation
import Navigation
import TestSupport
import Testing
import Types

@testable import AppShell

private let trackingOn = ["event_tracking": true]

@MainActor private final class FakeBackgroundTasks: BackgroundTaskRunner {
    var tasks: [Task<Void, Never>] = []
    func run(_ operation: @escaping @MainActor () async -> Void) { tasks.append(Task { await operation() }) }
}

@Suite("Container events (api.md §15)")
@MainActor struct ContainerEventTests {
    private func queue(_ container: AppContainer, _ events: FakeEventRepository) async -> [UsageEvent] {
        await container.events.settle()
        return events.queue
    }

    private func make(
        loggedIn: Bool = true, events: FakeEventRepository, auth: FakeAuthRepository? = nil,
        flags: [String: Bool] = trackingOn, tasks: any BackgroundTaskRunner = LiveBackgroundTaskRunner()
    ) throws -> AppContainer {
        try makeContainer(
            onboarded: true, loggedIn: loggedIn, auth: auth,
            featureFlags: FakeFeatureFlagsRepository(cached: flags), events: events, backgroundTasks: tasks)
    }

    @Test("a screen is recorded once per appearance, not again when the view is rebuilt or the app returns")
    func screens() async throws {
        let events = FakeEventRepository()
        let container = try make(events: events)
        container.lifecycle.screenChanged(container.router.visibleScreen)
        container.lifecycle.screenChanged(container.router.visibleScreen)
        container.lifecycle.enterBackground()
        container.events.enterForeground()
        container.lifecycle.screenChanged(container.router.visibleScreen)
        container.lifecycle.screenChanged(nil)
        container.router.show(.details(pokemonId: 25), in: .home)
        container.lifecycle.screenChanged(container.router.visibleScreen)
        container.router.homePath = []
        container.lifecycle.screenChanged(container.router.visibleScreen)
        await container.events.flush()
        let sent = events.sent.flatMap(\.events)
        #expect(sent.map(\.name) == [.appOpened, .screenViewed, .screenViewed, .screenViewed])
        #expect(sent.compactMap(\.screen) == [.home, .details, .home])
        #expect(sent.compactMap(\.pokemonId) == [25])
    }

    @Test("logout starts a new session; the old user's events keep their owner")
    func logout() async throws {
        let events = FakeEventRepository()
        let container = try make(events: events)
        container.lifecycle.screenChanged(container.router.visibleScreen)
        await container.session.logout()
        let queue = await queue(container, events)
        #expect(queue.map(\.name) == [.appOpened, .screenViewed, .appOpened])
        #expect(queue.map(\.userId) == ["u1", "u1", nil])
        #expect(queue.map(\.seq) == [1, 2, 1])
        #expect(queue[2].sessionId != queue[0].sessionId)
    }

    @Test("going to the background sends inside a background task")
    func backgroundSend() async throws {
        let events = FakeEventRepository()
        let tasks = FakeBackgroundTasks()
        let container = try make(events: events, tasks: tasks)
        container.lifecycle.enterBackground()
        #expect(tasks.tasks.count == 1)
        for task in tasks.tasks { await task.value }
        #expect(events.sent.map(\.authorized) == [true])
        #expect(events.queue.isEmpty)
    }

    @Test("a tapped notification records push_opened with the flavor topic")
    func push() async throws {
        let events = FakeEventRepository()
        let container = try make(events: events)
        container.links.openNotification(["type": "other", "pokemonId": "25"])
        container.links.openNotification(["type": "random_pokemon", "pokemonId": "25", "pokemonName": "pikachu"])
        let queue = await queue(container, events)
        #expect(queue.map(\.name) == [.appOpened, .pushOpened])
        #expect(queue.last?.topic == "random-pokemon-dev")
    }

    @Test("flag off records nothing; 403 feature_disabled turns it off and clears the queue")
    func flag() async throws {
        let off = FakeEventRepository()
        let container = try make(events: off, flags: ["event_tracking": false])
        container.lifecycle.screenChanged(container.router.visibleScreen)
        #expect(await queue(container, off).isEmpty)

        let events = FakeEventRepository()
        let other = try make(events: events)
        #expect(await queue(other, events).count == 1)
        other.featureFlags.disable(key: "event_tracking")
        other.lifecycle.screenChanged(other.router.visibleScreen)
        #expect(await queue(other, events).isEmpty)
        #expect(!other.router.isFeaturePausedPresented)
    }

    @Test("the Me switch turns sharing off and on")
    func toggle() async throws {
        let events = FakeEventRepository()
        let container = try make(events: events)
        #expect(container.profile.sharesUsageData)
        container.profile.sharesUsageData = false
        #expect(await queue(container, events).isEmpty)
        #expect(events.isSharingDisabled())
    }
}
