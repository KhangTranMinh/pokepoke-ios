import AuthDomain
import FavouriteDomain
import FlagDomain
import Navigation
import TestSupport
import Testing
import Types

@testable import FeatureExplore

/// Thẻ giả trên route đang có: `.creditHistory` cần đăng nhập và nằm sau cờ `credit_balance`.
private let quiz = ExploreCard(id: "quiz", route: .creditHistory, systemImage: "questionmark.circle")

@MainActor private struct Fixture {
    let router: Router
    let flags: FeatureFlagsStore
    let session: SessionStore
    let viewModel: ExploreViewModel

    init(flags values: [String: Bool], loggedIn: Bool = false) {
        let flags = FeatureFlagsStore(repository: FakeFeatureFlagsRepository(cached: values))
        let session = SessionStore(
            auth: FakeAuthRepository(session: loggedIn ? Fixtures.session() : nil),
            favourites: FavouritesStore(repository: FakeFavouritesRepository()))
        let router = Router(
            isLoggedIn: { session.isLoggedIn }, isOnboardingCompleted: { true },
            isFeatureEnabled: { flags.isEnabled($0) })
        self.router = router
        self.flags = flags
        self.session = session
        viewModel = ExploreViewModel(cards: [quiz], session: session, featureFlags: flags, router: router)
        router.selectedTab = .explore
    }
}

@Test("the card follows the flag of its route")
@MainActor func cardFollowsFlag() {
    let test = Fixture(flags: ["credit_balance": true])
    #expect(test.viewModel.cards == [quiz])
    #expect(test.viewModel.isVisible)
    test.flags.setOverride(false, for: .creditBalance)
    #expect(test.viewModel.cards.isEmpty)
    #expect(!test.viewModel.isVisible)
}

@Test("logged out: the card opens the login sheet, then the destination; closing the sheet stays on Explore")
@MainActor func loginGate() async {
    let test = Fixture(flags: ["credit_balance": true])
    #expect(test.viewModel.showsLoginHint)
    test.viewModel.open(quiz)
    #expect(test.router.isLoginPresented)
    #expect(test.router.explorePath.isEmpty)
    test.router.loginDismissed()
    #expect(test.router.selectedTab == .explore)
    #expect(test.router.explorePath.isEmpty)
}

@Test("logged in: the card opens the destination once, however often it is tapped")
@MainActor func open() async {
    let test = Fixture(flags: ["credit_balance": true], loggedIn: true)
    await test.session.start()
    #expect(!test.viewModel.showsLoginHint)
    test.viewModel.open(quiz)
    test.viewModel.open(quiz)
    #expect(test.router.explorePath == [.creditHistory])
    #expect(!test.router.isLoginPresented)
}

@Test("every card in the app has its texts and a destination that needs login")
@MainActor func appCards() {
    for card in ExploreCard.all { #expect(card.route.requiresLogin) }
    #expect(Set(ExploreCard.all.map(\.id)).count == ExploreCard.all.count)
}
