import InAppMessageDomain
import TestSupport
import Testing
import Types

@Suite("Message preference (api.md §21.3)")
@MainActor struct MessagePreferenceStoreTests {
    let repository = FakeInAppMessageRepository()

    @Test("the switch moves at once and stays when the server agrees")
    func set() async {
        let store = MessagePreferenceStore(repository: repository)
        await store.set(false)  // chưa biết giá trị: không gửi
        #expect(repository.sets.isEmpty)
        await store.load()
        #expect(store.promotions == true)
        await store.set(false)
        #expect(store.promotions == false)
        #expect(repository.sets == [false])
    }

    @Test("a failed change goes back and reports the error")
    func rollback() async {
        let store = MessagePreferenceStore(repository: repository)
        await store.load()
        let gate = Gate()
        repository.set(saving: .failure(.noConnection), gate: gate)
        let change = Task { await store.set(false) }
        for _ in 0..<2000 where repository.sets.isEmpty { try? await Task.sleep(for: .milliseconds(1)) }
        #expect(store.promotions == false)
        #expect(store.isSaving)
        await gate.open()
        await change.value
        #expect(store.promotions == true)
        #expect(store.error == .noConnection)
        #expect(!store.isSaving)
    }

    @Test("a late answer of the previous user is dropped")
    func userSwitch() async {
        let store = MessagePreferenceStore(repository: repository)
        await store.load()
        let gate = Gate()
        repository.set(saving: .success(false), gate: gate)
        let change = Task { await store.set(false) }
        for _ in 0..<2000 where repository.sets.isEmpty { try? await Task.sleep(for: .milliseconds(1)) }
        store.userChanged()
        await gate.open()
        await change.value
        #expect(store.promotions == nil)
        #expect(!store.isSaving)
    }
}
