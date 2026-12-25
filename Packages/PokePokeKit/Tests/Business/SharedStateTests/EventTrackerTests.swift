import Domain
import Foundation
import Synchronization
import TestSupport
import Testing
import Types

@testable import SharedState

private final class TestTime: Sendable {
    private let value = Mutex(Date(timeIntervalSince1970: 1_800_000_000))
    var now: Date { value.withLock { $0 } }
    func advance(_ seconds: TimeInterval) { value.withLock { $0 += seconds } }
}

@MainActor private final class World {
    var availability = EventTracker.Availability.on
    var userId: String?
}

@MainActor private struct Setup {
    let repository: FakeEventRepository
    let header = UsageSessionID()
    let world = World()
    let time = TestTime()
    let tracker: EventTracker

    init(
        userId: String? = nil, availability: EventTracker.Availability = .on,
        repository: FakeEventRepository = FakeEventRepository()
    ) {
        self.repository = repository
        world.userId = userId
        world.availability = availability
        let world = self.world
        let time = self.time
        tracker = EventTracker(
            repository: repository, sessionId: header, availability: { world.availability },
            userId: { world.userId }, now: { time.now })
    }

    var queue: [UsageEvent] {
        get async {
            await tracker.settle()
            return repository.queue
        }
    }
}

private func stored(_ id: String, session: String = "old-session", user: String? = nil) -> UsageEvent {
    UsageEvent(
        id: id, name: .screenViewed, sessionId: session, seq: 1, occurredAt: Date(timeIntervalSince1970: 0), userId: user,
        screen: .home)
}

@Suite("Event tracker (api.md §15)")
@MainActor struct EventTrackerTests {
    @Test("launch starts a session with app_opened; seq counts up and the header carries the session id")
    func launch() async throws {
        let setup = Setup()
        setup.tracker.screenViewed(.home)
        setup.tracker.screenViewed(.details, pokemonId: 25)
        let queue = await setup.queue
        #expect(queue.map(\.name) == [.appOpened, .screenViewed, .screenViewed])
        #expect(queue.map(\.seq) == [1, 2, 3])
        #expect(queue.map(\.pokemonId) == [nil, nil, 25])
        let session = try #require(setup.header.current)
        #expect(session.count == 36 && session == session.lowercased())
        #expect(queue.allSatisfy { $0.sessionId == session })
        #expect(Set(queue.map(\.id)).count == 3)
    }

    @Test("a new session needs 30 minutes in the background")
    func background() async {
        let setup = Setup()
        let first = setup.header.current
        setup.tracker.enterBackground()
        setup.time.advance(29 * 60)
        setup.tracker.enterForeground()
        #expect(setup.header.current == first)
        setup.tracker.enterBackground()
        setup.time.advance(30 * 60)
        setup.tracker.enterForeground()
        #expect(setup.header.current != first)
        let queue = await setup.queue
        #expect(queue.map(\.name) == [.appOpened, .appOpened])
        #expect(queue.map(\.seq) == [1, 1])
    }

    @Test("a notification tapped before the scene is active already belongs to the new session")
    func recordBeforeForeground() async {
        let setup = Setup()
        setup.tracker.enterBackground()
        setup.time.advance(31 * 60)
        setup.tracker.pushOpened(topic: "random-pokemon-dev")
        setup.tracker.enterForeground()
        let queue = await setup.queue
        #expect(queue.map(\.name) == [.appOpened, .appOpened, .pushOpened])
        #expect(queue.map(\.seq) == [1, 1, 2])
        #expect(queue.last?.topic == "random-pokemon-dev")
    }

    @Test("only the current user and this session's unowned events are sent with Bearer")
    func partition() async {
        let repository = FakeEventRepository(queue: [
            stored("old-unowned"), stored("other-user", user: "u2"), stored("mine", user: "u1"),
        ])
        let setup = Setup(repository: repository)  // app_opened chưa có user của phiên hiện tại
        setup.world.userId = "u1"
        setup.tracker.screenViewed(.home)
        await setup.tracker.flush()
        let sent = repository.sent
        #expect(sent.map(\.authorized) == [false, true])
        #expect(sent.first?.events.map(\.id) == ["old-unowned", "other-user"])
        #expect(sent.last?.events.map(\.name) == [.screenViewed, .appOpened, .screenViewed])
        #expect(sent.last?.events.first?.id == "mine")
        #expect(repository.queue.isEmpty)
    }

    @Test("logged out: nothing carries Bearer, including the previous user's events")
    func loggedOut() async {
        let repository = FakeEventRepository(queue: [stored("old", user: "u1")])
        let setup = Setup(repository: repository)
        await setup.tracker.flush()
        #expect(repository.sent.map(\.authorized) == [false])
        #expect(repository.sent.first?.events.count == 2)
    }

    @Test("after logout a new session starts and the old user's events stay without Bearer for the next user")
    func nextUser() async {
        let setup = Setup(userId: "u1")
        setup.world.userId = nil
        setup.tracker.startSession()
        setup.world.userId = "u2"
        await setup.tracker.flush()
        let sent = setup.repository.sent
        #expect(sent.map(\.authorized) == [false, true])
        #expect(sent.first?.events.map(\.userId) == ["u1"])
        #expect(sent.last?.events.map(\.userId) == [nil])
    }

    @Test("the 20th queued event triggers a send, the 19th does not")
    func threshold() async {
        let setup = Setup()
        for _ in 1...18 { setup.tracker.screenViewed(.home) }
        await setup.tracker.settle()
        for _ in 1...10 { await Task.yield() }
        #expect(setup.repository.sent.isEmpty)
        setup.tracker.screenViewed(.home)
        while setup.repository.sent.isEmpty { await Task.yield() }
        await setup.tracker.flush()
        #expect(setup.repository.sent.map(\.events.count) == [20])
        #expect(setup.repository.queue.isEmpty)
    }

    @Test("requests hold at most 30 events and the whole queue is sent")
    func batches() async {
        let repository = FakeEventRepository(queue: (1...65).map { stored("e\($0)") })
        let setup = Setup(repository: repository)
        await setup.tracker.flush()
        #expect(repository.sent.map(\.events.count) == [30, 30, 6])
        #expect(repository.queue.isEmpty)
    }

    @Test("the queue holds 500 events and drops the oldest")
    func full() async {
        let setup = Setup(availability: .unknown)
        for _ in 1...505 { setup.tracker.screenViewed(.home) }
        let queue = await setup.queue
        #expect(queue.count == 500)
        #expect(queue.first?.seq == 7)
        #expect(queue.last?.seq == 506)
    }

    @Test(
        "network errors, 401, 429 and 5xx keep the events for a later attempt",
        arguments: [
            AppError.noConnection, .server(status: 401, code: "unauthorized"), .server(status: 429, code: "rate_limited"),
            .server(status: 503, code: nil), .notFound,
        ])
    func kept(error: AppError) async {
        let setup = Setup()
        setup.repository.enqueue(.failure(error))
        setup.repository.enqueue(.success(()))
        await setup.tracker.flush()
        #expect(setup.repository.queue.count == 1)
        #expect(setup.repository.sent.count == 1)
        await setup.tracker.flush()
        #expect(setup.repository.queue.isEmpty)
        #expect(setup.repository.sent.map { $0.events.map(\.id) }[0] == setup.repository.sent[1].events.map(\.id))
    }

    @Test("400 and 413 drop the events", arguments: [400, 413])
    func dropped(status: Int) async {
        let setup = Setup()
        setup.repository.enqueue(.failure(.server(status: status, code: nil)))
        await setup.tracker.flush()
        #expect(setup.repository.queue.isEmpty)
        #expect(setup.repository.sent.count == 1)
    }

    @Test("403 feature_disabled clears the whole queue")
    func disabledByServer() async {
        let repository = FakeEventRepository(queue: [stored("a"), stored("b", user: "u9")])
        let setup = Setup(userId: "u1", repository: repository)
        repository.enqueue(.failure(.server(status: 403, code: "feature_disabled")))
        await setup.tracker.flush()
        #expect(await setup.queue.isEmpty)
        #expect(repository.sent.count == 1)
    }

    @Test("flag off clears the queue and records nothing, but the session id is still sent")
    func flagOff() async {
        let repository = FakeEventRepository(queue: [stored("a")])
        let setup = Setup(availability: .off, repository: repository)
        setup.tracker.screenViewed(.home)
        #expect(await setup.queue.isEmpty)
        await setup.tracker.flush()
        #expect(repository.sent.isEmpty)
        #expect(setup.header.current != nil)
    }

    @Test("flags never loaded: events wait; they are sent once the flag is on and removed if it is off")
    func unknownFlag() async {
        let setup = Setup(availability: .unknown)
        await setup.tracker.flush()
        #expect(setup.repository.sent.isEmpty)
        #expect(await setup.queue.count == 1)
        setup.world.availability = .on
        setup.tracker.availabilityChanged()
        await setup.tracker.flush()
        #expect(setup.repository.sent.count == 1)

        let other = Setup(availability: .unknown)
        other.world.availability = .off
        other.tracker.availabilityChanged()
        #expect(await other.queue.isEmpty)
    }

    @Test("switching sharing off clears the queue, stops recording and drops the header; the choice is remembered")
    func sharingOff() async {
        let setup = Setup()
        setup.tracker.setSharing(false)
        setup.tracker.screenViewed(.home)
        setup.tracker.startSession()
        #expect(await setup.queue.isEmpty)
        #expect(setup.header.current == nil)
        #expect(setup.repository.isSharingDisabled())

        let relaunched = Setup(repository: setup.repository)
        #expect(!relaunched.tracker.isSharingEnabled)
        #expect(relaunched.header.current == nil)
        #expect(await relaunched.queue.isEmpty)

        relaunched.tracker.setSharing(true)
        #expect(relaunched.header.current != nil)
        #expect(await relaunched.queue.map(\.name) == [.appOpened])
    }

    @Test("one send at a time; an event recorded while sending is not lost")
    func singleFlight() async {
        let setup = Setup()
        let gate = Gate()
        setup.repository.enqueue(.success(()), gate: gate)
        setup.repository.enqueue(.success(()))
        let first = Task { await setup.tracker.flush() }
        while setup.repository.sent.isEmpty { await Task.yield() }
        setup.tracker.screenViewed(.favourite)
        let second = Task { await setup.tracker.flush() }
        for _ in 1...10 { await Task.yield() }
        #expect(setup.repository.sent.count == 1)
        await gate.open()
        await first.value
        await second.value
        #expect(setup.repository.sent.map { $0.events.map(\.name) } == [[.appOpened], [.screenViewed]])
        #expect(setup.repository.queue.isEmpty)
    }

    @Test("sends periodically while the app is open and stops when cancelled")
    func periodic() async {
        let setup = Setup()
        let timer = Task { await setup.tracker.runPeriodicSend(interval: .milliseconds(5)) }
        while !setup.repository.queue.isEmpty || setup.repository.sent.isEmpty { await Task.yield() }
        timer.cancel()
        await timer.value
        #expect(setup.repository.sent.count == 1)
    }
}
