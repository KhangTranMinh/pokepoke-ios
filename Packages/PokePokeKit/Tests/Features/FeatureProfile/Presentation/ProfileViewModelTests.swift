import AnalyticsDomain
import AppearanceDomain
import AuthDomain
import CreditDomain
import FavouriteDomain
import FlagDomain
import Foundation
import InAppDomain
import Localization
import Navigation
import PaymentDomain
import TestSupport
import Testing
import Types

@testable import FeatureProfile

@MainActor
struct ProfileViewModelTests {
    let auth: FakeAuthRepository
    let session: SessionStore
    let router: Router
    let settingsOpened = CallCounter()

    init(loggedIn: Bool = true) {
        let auth = FakeAuthRepository(session: loggedIn ? Fixtures.session() : nil)
        self.auth = auth
        let session = SessionStore(auth: auth, favourites: FavouritesStore(repository: FakeFavouritesRepository()))
        self.session = session
        router = Router(isLoggedIn: { session.isLoggedIn }, isOnboardingCompleted: { true })
    }

    func makeViewModel() -> ProfileViewModel {
        let counter = settingsOpened
        let session = self.session
        return ProfileViewModel(
            session: session, featureFlags: FeatureFlagsStore(repository: FakeFeatureFlagsRepository()),
            credit: CreditStore(repository: FakeCreditRepository(), userId: { session.session?.userId }),
            payments: PaymentStore(
                repository: FakePaymentRepository(),
                credit: CreditStore(repository: FakeCreditRepository(), userId: { session.session?.userId }),
                userId: { session.session?.userId }),
            appearance: AppearanceStore(
                repository: FakeAppearanceRepository(), userId: { session.session?.userId }, isEnabled: { false }),
            events: EventTracker(
                repository: FakeEventRepository(), sessionId: UsageSessionID(), availability: { .on }, userId: { nil }),
            messagePreference: MessagePreferenceStore(repository: FakeInAppRepository()), router: router, appVersion: "0.1.0 (1)",
            openSettings: { counter.increment() })
    }

    @Test("language name follows the app language and exposes the version")
    func languageAndVersion() {
        let viewModel = makeViewModel()
        #expect(viewModel.languageName == L10n.string(L10n.language == "vi" ? "profile_language_vi" : "profile_language_en"))
        #expect(viewModel.appVersion == "0.1.0 (1)")
        #expect(L10n.string("profile_language_en", language: "en") == "English")
        #expect(L10n.string("profile_language_vi", language: "vi") == "Tiếng Việt")
    }

    @Test("session mirrors the store")
    func sessionMirrorsStore() {
        #expect(makeViewModel().session == Fixtures.session())
        #expect(Self(loggedIn: false).makeViewModel().session == nil)
    }

    @Test("logout signs out through the store and returns to the Me tab")
    func logout() async {
        let viewModel = makeViewModel()
        router.selectedTab = .favourite
        router.mePath = [.sessions]
        await viewModel.logout()
        #expect(auth.logoutCount == 1)
        #expect(auth.clearCount == 1)
        #expect(session.session == nil)
        #expect(!viewModel.isLoggingOut)
        #expect(router.selectedTab == .me)
        #expect(router.mePath.isEmpty)
    }

    @Test("openSessions pushes Sessions when logged in")
    func openSessionsLoggedIn() {
        router.selectedTab = .me
        makeViewModel().openSessions()
        #expect(router.mePath == [.sessions])
        #expect(!router.isLoginPresented)
    }

    @Test("openSessions while logged out presents the login sheet")
    func openSessionsLoggedOut() {
        let test = Self(loggedIn: false)
        test.router.selectedTab = .me
        test.makeViewModel().openSessions()
        #expect(test.router.isLoginPresented)
        #expect(test.router.mePath.isEmpty)
    }

    @Test("login presents the login sheet")
    func login() {
        makeViewModel().login()
        #expect(router.isLoginPresented)
    }

    @Test("openLanguageSettings calls the closure")
    func openLanguageSettings() {
        makeViewModel().openLanguageSettings()
        #expect(settingsOpened.value == 1)
    }

    @Test("refreshAccount updates name and email, errors are ignored, logged out does nothing")
    func refreshAccount() async {
        let viewModel = makeViewModel()
        auth.accountResult = .failure(.noConnection)
        await viewModel.refreshAccount()
        #expect(viewModel.session == Fixtures.session())
        auth.accountResult = .success(
            Session(
                userId: "u1", email: "new@example.com", displayName: "Gary",
                loggedInAt: Date(timeIntervalSince1970: 0)))
        await viewModel.refreshAccount()
        #expect(viewModel.session?.displayName == "Gary")
        let loggedOut = Self(loggedIn: false)
        loggedOut.auth.accountResult = .success(Fixtures.session())
        await loggedOut.makeViewModel().refreshAccount()
        #expect(loggedOut.session.session == nil)
    }
}
