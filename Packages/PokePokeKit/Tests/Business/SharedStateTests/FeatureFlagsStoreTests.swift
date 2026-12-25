import Domain
import Foundation
import SharedState
import Synchronization
import TestSupport
import Testing
import Types

/// Giờ giả chỉnh được.
private final class TestTime: Sendable {
    private let value = Mutex(Date(timeIntervalSince1970: 1_000))
    var now: Date { value.withLock { $0 } }
    func advance(_ seconds: TimeInterval) { value.withLock { $0 += seconds } }
}

@MainActor
struct FeatureFlagsStoreTests {
    private let time = TestTime()

    private func makeStore(_ repository: FakeFeatureFlagsRepository) -> FeatureFlagsStore {
        let time = time
        return FeatureFlagsStore(repository: repository, now: { time.now })
    }

    @Test("without a saved copy everything is off, even when the server is unreachable")
    func nothingSaved() async {
        let store = makeStore(FakeFeatureFlagsRepository())
        #expect(AppFeature.allCases.allSatisfy { !store.isEnabled($0) })
        await store.refresh()
        #expect(AppFeature.allCases.allSatisfy { !store.isEnabled($0) })
    }

    @Test("offline keeps the saved copy")
    func offline() async {
        let store = makeStore(FakeFeatureFlagsRepository(cached: ["credit_balance": true]))
        #expect(store.isEnabled(.creditBalance))
        await store.refresh()
        #expect(store.isEnabled(.creditBalance))
    }

    @Test("fetched flags are saved, unknown keys ignored, missing keys off")
    func fetched() async {
        let repository = FakeFeatureFlagsRepository(cached: ["chatbot": true])
        repository.enqueue(.success(["quiz": true, "something_new": true]))
        let store = makeStore(repository)
        var changes = 0
        store.onChange = { changes += 1 }
        await store.refresh()
        #expect(store.isEnabled(.quiz))
        #expect(!store.isEnabled(.chatbot))
        #expect(repository.cached()["quiz"] == true)
        #expect(changes == 1)
    }

    @Test("foreground does not fetch again within 5 minutes of a success")
    func throttle() async {
        let repository = FakeFeatureFlagsRepository()
        repository.enqueue(.success([:]))
        let store = makeStore(repository)
        await store.refreshIfStale()
        time.advance(299)
        await store.refreshIfStale()
        #expect(repository.fetchCount == 1)
        time.advance(1)
        await store.refreshIfStale()
        #expect(repository.fetchCount == 2)
    }

    @Test("a failed fetch does not start the 5 minute window")
    func failureRetries() async {
        let repository = FakeFeatureFlagsRepository()
        let store = makeStore(repository)
        await store.refreshIfStale()
        await store.refreshIfStale()
        #expect(repository.fetchCount == 2)
    }

    @Test("overlapping refreshes share one request")
    func singleFlight() async {
        let repository = FakeFeatureFlagsRepository()
        repository.enqueue(.success([:]))
        let store = makeStore(repository)
        async let first: Void = store.refresh()
        async let second: Void = store.refresh()
        _ = await (first, second)
        #expect(repository.fetchCount == 1)
    }

    @Test("a response from before a reload is dropped")
    func staleResponse() async {
        let repository = FakeFeatureFlagsRepository()
        let gate = Gate()
        repository.enqueue(.success(["quiz": true]), gate: gate)
        repository.enqueue(.success(["chatbot": true]))
        let store = makeStore(repository)
        let old = store.reload()
        while repository.fetchCount == 0 { await Task.yield() }
        await store.reload().value
        await gate.open()
        await old.value
        #expect(!store.isEnabled(.quiz))
        #expect(store.isEnabled(.chatbot))
        #expect(repository.cached() == ["chatbot": true])
    }

    @Test("403 turns the flag off at once and fetches again")
    func disable() async {
        let repository = FakeFeatureFlagsRepository(cached: ["quiz": true])
        let store = makeStore(repository)
        store.disable(key: "quiz")
        #expect(!store.isEnabled(.quiz))
        #expect(repository.cached()["quiz"] == false)
        await store.waitForPendingLoad()
        #expect(repository.fetchCount == 1)
    }

    @Test("forced values win over the server and survive a restart")
    func overrides() async {
        let repository = FakeFeatureFlagsRepository()
        repository.enqueue(.success(["quiz": true]))
        let store = makeStore(repository)
        await store.refresh()
        store.setOverride(false, for: .quiz)
        store.setOverride(true, for: .chatbot)
        #expect(!store.isEnabled(.quiz))
        #expect(store.serverValue(.quiz))
        #expect(makeStore(repository).isEnabled(.chatbot))
        store.setOverride(nil, for: .quiz)
        #expect(store.isEnabled(.quiz))
    }

    @Test("waiting for a pending load gives up after the timeout")
    func waitTimeout() async {
        let repository = FakeFeatureFlagsRepository()
        let gate = Gate()
        repository.enqueue(.success(["quiz": true]), gate: gate)
        let store = makeStore(repository)
        let load = store.reload()
        await store.waitForPendingLoad(timeout: .milliseconds(10))
        #expect(!store.isEnabled(.quiz))
        await gate.open()
        await load.value
        #expect(store.isEnabled(.quiz))
    }
}
