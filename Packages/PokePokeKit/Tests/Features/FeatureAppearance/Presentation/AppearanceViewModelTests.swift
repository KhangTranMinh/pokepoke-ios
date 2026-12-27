import AppearanceDomain
import AuthDomain
import FavouriteDomain
import FlagDomain
import Foundation
import Navigation
import PaymentDomain
import TestSupport
import Testing
import Types

@testable import FeatureAppearance

private let options = (
    frames: [
        AppearanceOption(id: "basic", requiredPlan: "monthly"), AppearanceOption(id: "gold", requiredPlan: "yearly"),
        AppearanceOption(id: "neon", requiredPlan: "yearly"),
    ],
    themes: [
        AppearanceOption(id: "fire", requiredPlan: "monthly"), AppearanceOption(id: "dragon", requiredPlan: "yearly"),
        AppearanceOption(id: "shadow", requiredPlan: "yearly"),
    ],
    icons: [
        AppearanceOption(id: "fire", requiredPlan: "monthly"), AppearanceOption(id: "dragon", requiredPlan: "yearly"),
        AppearanceOption(id: "shadow", requiredPlan: "yearly"),
    ]
)

private func appearance(selected: AppearanceSelection, effective: AppearanceSelection) -> Appearance {
    Appearance(selected: selected, effective: effective, frames: options.frames, themes: options.themes, icons: options.icons)
}

private func monthly(_ status: Subscription.Status = .active) -> Subscription {
    Subscription(
        planId: "monthly", status: status, currentPeriodStart: .distantPast, currentPeriodEnd: .distantFuture)
}

@MainActor private struct Setup {
    let repository: FakeAppearanceRepository
    let payment = FakePaymentRepository()
    let session: SessionStore
    let router: Router
    let store: AppearanceStore
    let viewModel: AppearanceViewModel
    let switcher: FakeAppIconSwitcher

    init(current: Appearance, subscription: Subscription? = monthly(), plans: Bool = true, icons: Bool = true) {
        let session = SessionStore(
            auth: FakeAuthRepository(session: Fixtures.session(), token: "t"),
            favourites: FavouritesStore(repository: FakeFavouritesRepository()))
        self.session = session
        let repository = FakeAppearanceRepository()
        repository.enqueue(.success(current))
        self.repository = repository
        payment.enqueueSubscription(.success(subscription))
        let flags = FeatureFlagsStore(
            repository: FakeFeatureFlagsRepository(cached: ["appearance": true, "subscription": plans]))
        router = Router(
            isLoggedIn: { session.isLoggedIn }, isOnboardingCompleted: { true }, isFeatureEnabled: { _ in true })
        router.selectedTab = .me
        store = AppearanceStore(repository: repository, userId: { session.session?.userId }, isEnabled: { true })
        switcher = FakeAppIconSwitcher(isSupported: icons)
        let appIcon = AppIconStore(
            switcher: switcher, appearance: store, isSignedIn: { true }, isEnabled: { true })
        appIcon.becameActive()
        store.onChange = { Task { await appIcon.sync() } }
        viewModel = AppearanceViewModel(
            store: store, appIcon: appIcon, payment: payment, pokemon: FakePokemonRepository(), session: session, featureFlags: flags,
            router: router)
    }

    func theme(_ id: String?) throws -> AppearanceChoice {
        try #require(viewModel.themeChoices.first { $0.itemId == id })
    }
}

@Suite("Appearance screen (api.md §20)")
@MainActor struct AppearanceViewModelTests {
    @Test("unknown ids are not listed; locks follow the plan")
    func choices() async {
        let test = Setup(current: appearance(selected: .init(), effective: .init()))
        await test.viewModel.load()
        #expect(test.viewModel.phase == .loaded)
        #expect(test.viewModel.frameChoices.map(\.itemId) == [nil, "basic", "gold"])
        #expect(test.viewModel.themeChoices.map(\.itemId) == [nil, "fire", "dragon"])
        #expect(test.viewModel.themeChoices.map(\.lockedPlan) == [nil, nil, "yearly"])
    }

    @Test("without a plan everything but the default is locked")
    func noPlan() async {
        let test = Setup(current: appearance(selected: .init(), effective: .init()), subscription: monthly(.expired))
        await test.viewModel.load()
        #expect(test.viewModel.themeChoices.map(\.lockedPlan) == [nil, "monthly", "yearly"])
    }

    @Test("an unknown id in use shows the default; a lapsed choice is marked as waiting")
    func drawnFromEffective() async throws {
        let test = Setup(
            current: appearance(selected: .init(themeId: "dragon"), effective: .init(frameId: "neon")))
        await test.viewModel.load()
        #expect(test.viewModel.frameChoices.first?.isCurrent == true)
        let dragon = try test.theme("dragon")
        #expect(!dragon.isCurrent && dragon.isWaiting)
    }

    @Test("saving one field sends the other selected values back, unknown ids included")
    func put() async throws {
        let selected = AppearanceSelection(avatarPokemonId: 7, frameId: "neon", themeId: "dragon", iconId: "fire")
        let test = Setup(current: appearance(selected: selected, effective: .init(avatarPokemonId: 7)))
        test.repository.enqueueUpdate(.success(.saved(appearance(selected: selected, effective: selected))))
        await test.viewModel.load()
        await test.viewModel.selectTheme(try test.theme("fire"))
        await test.viewModel.selectAvatar(25)
        var expected = selected
        expected.themeId = "fire"
        #expect(test.repository.sent.first == expected)
        var second = selected
        second.avatarPokemonId = 25
        #expect(test.repository.sent.last == second)
    }

    @Test("tapping what is in use sends nothing, so a waiting choice is not lost")
    func tapCurrent() async throws {
        let test = Setup(current: appearance(selected: .init(themeId: "dragon"), effective: .init()))
        await test.viewModel.load()
        await test.viewModel.selectTheme(try test.theme(nil))
        #expect(test.repository.sent.isEmpty)
    }

    @Test("a locked item leads to the subscription screen only when that flag is on", arguments: [true, false])
    func locked(plans: Bool) async throws {
        let test = Setup(current: appearance(selected: .init(), effective: .init()), plans: plans)
        await test.viewModel.load()
        await test.viewModel.selectTheme(try test.theme("dragon"))
        #expect(test.repository.sent.isEmpty)
        #expect(test.router.mePath == (plans ? [.subscription] : []))
    }

    @Test("plan_required keeps the drawing and reloads the plan")
    func planRequired() async throws {
        let test = Setup(current: appearance(selected: .init(), effective: .init()))
        test.repository.enqueueUpdate(.success(.planRequired("yearly")))
        await test.viewModel.load()
        await test.viewModel.selectTheme(try test.theme("fire"))
        #expect(test.viewModel.requiredPlan == "yearly")
        #expect(test.viewModel.error == nil)
        #expect(test.store.themeId == nil)
        #expect(test.repository.getCalls == 2)
    }

    @Test("icons are listed like frames and hidden when the device cannot change them", arguments: [true, false])
    func icons(supported: Bool) async {
        let test = Setup(current: appearance(selected: .init(), effective: .init()), icons: supported)
        await test.viewModel.load()
        #expect(test.viewModel.iconChoices.map(\.itemId) == (supported ? [nil, "fire", "dragon"] : []))
        #expect(test.viewModel.iconChoices.map(\.lockedPlan) == (supported ? [nil, nil, "yearly"] : []))
    }

    @Test("choosing an icon saves it, then changes the app icon")
    func chooseIcon() async throws {
        let test = Setup(current: appearance(selected: .init(themeId: "fire"), effective: .init(themeId: "fire")))
        let chosen = AppearanceSelection(themeId: "fire", iconId: "fire")
        test.repository.enqueueUpdate(.success(.saved(appearance(selected: chosen, effective: chosen))))
        await test.viewModel.load()
        await test.viewModel.selectIcon(try #require(test.viewModel.iconChoices.first { $0.itemId == "fire" }))
        #expect(test.repository.sent == [chosen])
        for _ in 0..<2000 where test.switcher.calls.isEmpty { try? await Task.sleep(for: .milliseconds(1)) }
        #expect(test.switcher.calls == [.fire])
    }

    @Test("a failed save shows an error")
    func saveFailure() async throws {
        let test = Setup(current: appearance(selected: .init(), effective: .init()))
        test.repository.enqueueUpdate(.failure(.noConnection))
        await test.viewModel.load()
        await test.viewModel.selectTheme(try test.theme("fire"))
        #expect(test.viewModel.error == .noConnection)
        #expect(!test.viewModel.isSaving)
    }

    @Test("an unknown plan locks nothing and lets the server answer")
    func planUnknown() async {
        let test = Setup(current: appearance(selected: .init(), effective: .init()))
        test.payment.enqueueSubscription(.failure(.noConnection))  // hàng đợi: lần đầu vẫn là gói tháng
        await test.viewModel.load()
        #expect(test.viewModel.themeChoices.map(\.lockedPlan) == [nil, nil, "yearly"])
        let unknown = AppearanceChoice.list(
            options: options.themes, known: { _ in true }, current: nil, saved: nil, plan: nil)
        #expect(unknown.allSatisfy { $0.lockedPlan == nil })
    }
}
