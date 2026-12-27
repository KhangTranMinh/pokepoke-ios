import AppearanceDomain
import Foundation
import TestSupport
import Testing
import Types

private let chosen = AppearanceSelection(avatarPokemonId: 25, frameId: "gold", themeId: "dragon", iconId: "fire")

/// Đã hết gói năm: chỉ avatar còn hiệu lực.
private let lapsed = Appearance(
    selected: chosen, effective: AppearanceSelection(avatarPokemonId: 25),
    avatarImageURL: URL(string: "https://dev.example/images/thumb/25.png"))

private let themed = Appearance(selected: chosen, effective: chosen)

@MainActor private final class Setup {
    var userId: String? = "u1"
    var isEnabled = true
    let repository: FakeAppearanceRepository
    private(set) var store: AppearanceStore!

    init(saved: Appearance? = nil) {
        repository = FakeAppearanceRepository(saved: saved)
        store = AppearanceStore(
            repository: repository, userId: { [unowned self] in userId }, isEnabled: { [unowned self] in isEnabled })
    }

    func changeUser(_ id: String?) {
        userId = id
        store.userChanged()
    }

    func until(_ condition: () -> Bool) async {
        for _ in 0..<2000 where !condition() { try? await Task.sleep(for: .milliseconds(1)) }
        #expect(condition())
    }
}

@Suite("Appearance store (api.md §20)")
@MainActor struct AppearanceStoreTests {
    @Test("draws from effective, never from selected")
    func effective() async {
        let test = Setup()
        test.repository.enqueue(.success(lapsed))
        await test.store.refresh()
        #expect(test.store.themeId == nil)
        #expect(test.store.frameId == nil)
        #expect(test.store.avatarImageURL == lapsed.avatarImageURL)
        #expect(test.store.appearance?.selected == chosen)
    }

    @Test("an offline start draws the saved copy of this user")
    func offlineStart() async {
        let test = Setup(saved: themed)
        #expect(test.store.themeId == "dragon")
        #expect(await test.store.refresh() == .noConnection)
        #expect(test.store.themeId == "dragon")
    }

    @Test("signing out returns to the default at once and forgets the copy")
    func signOut() {
        let test = Setup(saved: themed)
        test.changeUser(nil)
        #expect(test.store.appearance == nil)
        #expect(test.store.themeId == nil)
        #expect(test.repository.stored == nil)
    }

    @Test("another user does not see the previous copy")
    func userSwitch() {
        let test = Setup(saved: themed)
        test.changeUser("u2")
        #expect(test.store.themeId == nil)
        #expect(test.store.frameId == nil)
    }

    @Test("with the flag off there is nothing to draw and nothing is asked")
    func flagOff() async {
        let test = Setup(saved: themed)
        test.isEnabled = false
        #expect(test.store.themeId == nil)
        #expect(test.store.avatarImageURL == nil)
        await test.store.refresh()
        #expect(test.repository.getCalls == 0)
    }

    @Test("a late refresh of the previous user is dropped")
    func lateRefresh() async {
        let test = Setup()
        let gate = Gate()
        test.repository.enqueue(.success(themed), gate: gate)
        let refresh = Task { await test.store.refresh() }
        await test.until { test.repository.getCalls == 1 }
        test.changeUser("u2")
        await gate.open()
        _ = await refresh.value
        #expect(test.store.appearance == nil)
        #expect(test.repository.stored == nil)
    }

    @Test("a late save of the previous user is dropped", arguments: [true, false])
    func lateSave(succeeds: Bool) async throws {
        let test = Setup(saved: lapsed)
        let gate = Gate()
        test.repository.enqueueUpdate(succeeds ? .success(.saved(themed)) : .failure(.noConnection), gate: gate)
        let save = Task { try await test.store.save(chosen) }
        await test.until { !test.repository.sent.isEmpty }
        test.changeUser(nil)
        await gate.open()
        #expect(try await save.value == nil)
        #expect(test.store.appearance == nil)
        #expect(test.repository.stored == nil)
    }

    @Test("a save wins over a refresh that was already on its way")
    func saveBeatsRefresh() async throws {
        let test = Setup(saved: lapsed)
        let gate = Gate()
        test.repository.enqueue(.success(lapsed), gate: gate)
        test.repository.enqueueUpdate(.success(.saved(themed)))
        let refresh = Task { await test.store.refresh() }
        await test.until { test.repository.getCalls == 1 }
        _ = try await test.store.save(chosen)
        await gate.open()
        _ = await refresh.value
        #expect(test.store.themeId == "dragon")
        #expect(test.repository.stored == themed)
    }
}
