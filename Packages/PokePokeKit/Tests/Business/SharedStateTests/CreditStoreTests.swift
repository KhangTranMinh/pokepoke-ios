import Domain
import TestSupport
import Testing
import Types

@testable import SharedState

@MainActor private final class User {
    var id: String?
    init(_ id: String?) { self.id = id }
}

@MainActor private func makeStore(_ repository: FakeCreditRepository, _ user: User) -> CreditStore {
    CreditStore(repository: repository, userId: { user.id })
}

@Suite("CreditStore (api.md §14.3)")
@MainActor struct CreditStoreTests {
    @Test("the balance comes from the server and is saved")
    func refresh() async {
        let repository = FakeCreditRepository()
        repository.enqueueBalance(.success(20))
        let store = makeStore(repository, User("u1"))
        #expect(store.balance == nil)
        await store.refresh()
        #expect(store.balance == 20)
        #expect(!store.isStale)
        #expect(repository.saved == 20)
    }

    @Test("offline shows the saved balance marked as not updated, then recovers")
    func offline() async {
        let repository = FakeCreditRepository(saved: ("u1", 35))
        repository.enqueueBalance(.failure(.noConnection))
        repository.enqueueBalance(.success(40))
        let store = makeStore(repository, User("u1"))
        #expect(store.balance == 35)
        #expect(!store.isStale)
        await store.refresh()
        #expect(store.balance == 35)
        #expect(store.isStale)
        await store.refresh()
        #expect(store.balance == 40)
        #expect(!store.isStale)
    }

    @Test("a cancelled load changes nothing")
    func cancelled() async {
        let repository = FakeCreditRepository(saved: ("u1", 35))
        repository.enqueueBalance(.failure(.cancelled))
        let store = makeStore(repository, User("u1"))
        await store.refresh()
        #expect(store.balance == 35)
        #expect(!store.isStale)
    }

    @Test("a balance saved by another user is never shown")
    func otherUser() {
        let store = makeStore(FakeCreditRepository(saved: ("u1", 35)), User("u2"))
        #expect(store.balance == nil)
    }

    @Test("signing out removes the saved balance and no request is sent")
    func signOut() async {
        let repository = FakeCreditRepository(saved: ("u1", 35))
        let user = User("u1")
        let store = makeStore(repository, user)
        user.id = nil
        store.userChanged()
        #expect(store.balance == nil)
        #expect(repository.saved == nil)
        await store.refresh()
        #expect(repository.balanceCalls == 0)
    }

    @Test("a request started before signing out is dropped when it finishes afterwards", arguments: [nil, "u2"])
    func lateResponse(nextUser: String?) async {
        let repository = FakeCreditRepository()
        let gate = Gate()
        repository.enqueueBalance(.success(99), gate: gate)
        let user = User("u1")
        let store = makeStore(repository, user)
        let ticket = store.ticket()
        let loading = Task { await store.refresh() }
        while repository.balanceCalls == 0 { await Task.yield() }

        user.id = nil
        store.userChanged()
        user.id = nextUser
        store.userChanged()
        await gate.open()
        await loading.value
        store.update(balance: 77, ticket: ticket)

        #expect(store.balance == nil)
        #expect(repository.saved == nil)
    }

    @Test("creditBalance from another response is used and beats an older load")
    func update() async {
        let repository = FakeCreditRepository()
        let gate = Gate()
        repository.enqueueBalance(.success(20), gate: gate)
        let store = makeStore(repository, User("u1"))
        let loading = Task { await store.refresh() }
        while repository.balanceCalls == 0 { await Task.yield() }
        store.update(balance: 19, ticket: store.ticket())
        await gate.open()
        await loading.value
        #expect(store.balance == 19)
        #expect(repository.saved == 19)
    }
}
