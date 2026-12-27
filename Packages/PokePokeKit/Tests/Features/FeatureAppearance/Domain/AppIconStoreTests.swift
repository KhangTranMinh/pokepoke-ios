import AppearanceDomain
import TestSupport
import Testing
import Types

private func appearance(effective iconId: String?, selected: String? = "dragon") -> Appearance {
    Appearance(selected: .init(iconId: selected), effective: .init(iconId: iconId))
}

@MainActor private final class Setup {
    var userId: String? = "u1"
    var isEnabled = true
    let repository: FakeAppearanceRepository
    let switcher: FakeAppIconSwitcher
    private(set) var appearanceStore: AppearanceStore!
    private(set) var icons: AppIconStore!

    init(current: String? = nil, supported: Bool = true, saved: Appearance? = nil) {
        repository = FakeAppearanceRepository(saved: saved)
        switcher = FakeAppIconSwitcher(isSupported: supported, currentIconId: current)
        appearanceStore = AppearanceStore(
            repository: repository, userId: { [unowned self] in userId }, isEnabled: { [unowned self] in isEnabled })
        icons = AppIconStore(
            switcher: switcher, appearance: appearanceStore, isSignedIn: { [unowned self] in userId != nil },
            isEnabled: { [unowned self] in isEnabled })
    }

    /// Mở app (active) với câu trả lời của server.
    func open(_ answer: Appearance) async {
        repository.enqueue(.success(answer))
        await appearanceStore.refresh()
        icons.becameActive()
        await icons.sync()
    }

    func changeUser(_ id: String?) async {
        userId = id
        appearanceStore.userChanged()
        await icons.sync()
    }
}

@Suite("App icon follows effective.iconId (api.md §20)")
@MainActor struct AppIconStoreTests {
    @Test("sets the effective icon once; an unchanged icon makes no call")
    func once() async {
        let test = Setup()
        await test.open(appearance(effective: "fire"))
        await test.icons.sync()
        #expect(test.switcher.calls == [.fire])
        let same = Setup(current: "water")
        await same.open(appearance(effective: "water"))
        #expect(same.switcher.calls.isEmpty)
    }

    @Test("a plan that ended or an unknown id returns to the default", arguments: [String?.none, "shadow"])
    func ended(effective: String?) async {
        let test = Setup(current: "dragon")
        await test.open(appearance(effective: effective))
        #expect(test.switcher.calls == [nil])
        #expect(test.switcher.currentIconId == nil)
    }

    @Test("an unknown id on the default icon makes no call")
    func unknownOnDefault() async {
        let test = Setup()
        await test.open(appearance(effective: "shadow"))
        #expect(test.switcher.calls.isEmpty)
    }

    @Test("a saved copy alone changes nothing")
    func savedOnly() async {
        let test = Setup(current: "fire", saved: appearance(effective: nil))
        test.icons.becameActive()
        await test.icons.sync()
        #expect(test.switcher.calls.isEmpty)
    }

    @Test("nothing happens until the app is active")
    func inactive() async {
        let test = Setup(current: "fire")
        test.userId = nil
        await test.icons.sync()
        test.icons.becameActive()
        test.icons.resignedActive()
        await test.icons.sync()
        #expect(test.switcher.calls.isEmpty)
        test.icons.becameActive()
        await test.icons.sync()
        #expect(test.switcher.calls == [nil])
    }

    @Test("a device without alternate icons is never asked")
    func unsupported() async {
        let test = Setup(supported: false)
        await test.open(appearance(effective: "fire"))
        await test.changeUser(nil)
        #expect(test.switcher.calls.isEmpty)
    }

    @Test("with the flag off a signed-in user's icon is not touched")
    func flagOff() async {
        let test = Setup(current: "fire")
        await test.open(appearance(effective: nil))
        test.isEnabled = false
        test.switcher.currentIconId = "water"
        await test.icons.sync()
        #expect(test.switcher.calls == [nil])
    }

    @Test("a failure is not retried until the next open or an explicit retry")
    func failure() async {
        let test = Setup()
        test.switcher.succeeds = false
        await test.open(appearance(effective: "fire"))
        await test.icons.sync()
        test.icons.resignedActive()
        test.icons.becameActive()
        await test.icons.sync()
        #expect(test.switcher.calls == [.fire])
        test.icons.enteredBackground()
        test.icons.becameActive()
        await test.icons.sync()
        #expect(test.switcher.calls == [.fire, .fire])
        test.switcher.succeeds = true
        await test.icons.retry()
        #expect(test.switcher.currentIconId == "fire")
    }

    @Test("signing out returns to the default even with the flag off; the next user gets their own icon")
    func userSwitch() async {
        let test = Setup()
        await test.open(appearance(effective: "fire"))
        test.isEnabled = false
        await test.changeUser(nil)
        #expect(test.switcher.calls == [.fire, nil])
        test.isEnabled = true
        await test.changeUser("u2")
        #expect(test.switcher.calls == [.fire, nil])  // chưa có câu trả lời của u2
        test.repository.enqueue(.success(appearance(effective: "water")))
        await test.appearanceStore.refresh()
        await test.icons.sync()
        #expect(test.switcher.currentIconId == "water")
    }

    @Test("a change that arrives while the system call runs is applied after it")
    func changeInFlight() async {
        let test = Setup()
        let gate = Gate()
        test.switcher.gate = gate
        test.repository.enqueue(.success(appearance(effective: "fire")))
        test.repository.enqueue(.success(appearance(effective: "water")))
        await test.appearanceStore.refresh()
        test.icons.becameActive()
        let first = Task { await test.icons.sync() }
        for _ in 0..<2000 where test.switcher.calls.isEmpty { try? await Task.sleep(for: .milliseconds(1)) }
        await test.appearanceStore.refresh()
        await test.icons.sync()  // vòng đang chạy lo tiếp
        test.switcher.gate = nil
        await gate.open()
        await first.value
        #expect(test.switcher.calls == [.fire, .water])
    }
}
