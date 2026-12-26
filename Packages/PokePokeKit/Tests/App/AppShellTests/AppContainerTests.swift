import AnalyticsDomain
import AppUpdateDomain
import ChatDomain
import CreditDomain
import FeatureAuth
import FeatureExplore
import FlagDomain
import Foundation
import HeartbeatDomain
import Navigation
import OnboardingDomain
import QuizDomain
import ShopDomain
import TestSupport
import Testing
import Types

@testable import AppShell

struct NoGoogle: GoogleSignInProviding {
    func idToken() async -> GoogleIdTokenResult { .failed }
    func handle(_ url: URL) -> Bool { url.scheme == "com.googleusercontent.apps.test" }
}

@MainActor
func makeContainer(
    onboarded: Bool, loggedIn: Bool, google: any GoogleSignInProviding = NoGoogle(),
    auth: FakeAuthRepository? = nil, permission: any NotificationPermission = FakeNotificationPermission(),
    store: InMemoryKeyValueStore? = nil,
    heartbeat: any HeartbeatRepository = FakeHeartbeatRepository(),
    appConfig: any AppConfigRepository = FakeAppConfigRepository(),
    featureFlags: any FeatureFlagsRepository = FakeFeatureFlagsRepository(),
    credit: any CreditRepository = FakeCreditRepository(),
    events: any EventRepository = FakeEventRepository(),
    quiz: any QuizRepository = FakeQuizRepository(),
    chat: any ChatRepository = FakeChatRepository(),
    payments: any StoreRepository = FakeStoreRepository(),
    backgroundTasks: any BackgroundTaskRunner = LiveBackgroundTaskRunner(),
    exploreCards: [ExploreCard] = ExploreCard.all
) throws -> AppContainer {
    let store = store ?? InMemoryKeyValueStore(onboarded ? ["onboarding.completed": "true"] : [:])
    let config = AppConfig(
        envName: "dev", baseURL: try #require(URL(string: "https://dev.pokepoke-khang.duckdns.org/")),
        deeplinkScheme: "pokepoke-dev", googleIOSClientID: nil, googleServerClientID: "web",
        appVersion: "0.1.0", buildNumber: 1)
    return AppContainer(
        config: config, settings: AppSettings(store: store), pokemon: FakePokemonRepository(),
        favouritesRepository: FakeFavouritesRepository(),
        auth: auth ?? FakeAuthRepository(session: loggedIn ? Fixtures.session() : nil), google: google,
        notificationPermission: permission, heartbeatRepository: heartbeat,
        appConfigRepository: appConfig, featureFlagsRepository: featureFlags, creditRepository: credit,
        eventRepository: events, quizRepository: quiz, chatRepository: chat, storeRepository: payments, backgroundTasks: backgroundTasks,
        exploreCards: exploreCards,
        device: DeviceEnvironment(osVersion: "27.0", deviceModel: "iPhone 17 (Simulator)"))
}

@Test("cold-start deeplink to a Pokémon: onboarding, then login, then details")
@MainActor func coldStart() throws {
    let container = try makeContainer(onboarded: false, loggedIn: false)
    container.open(try #require(URL(string: "pokepoke-dev://pokemon/25")))
    #expect(!container.router.isLoginPresented)  // chờ onboarding
    container.makeOnboardingViewModel().finish()
    #expect(container.router.isLoginPresented)
    #expect(container.router.homePath.isEmpty)
}

@Test("notification payload opens details when logged in, wrong type is ignored")
@MainActor func notification() throws {
    let container = try makeContainer(onboarded: true, loggedIn: true)
    container.openNotification(["type": "other", "pokemonId": "25"])
    #expect(container.router.homePath.isEmpty)
    container.openNotification(["type": "random_pokemon", "pokemonId": "25"])
    #expect(container.router.homePath == [.details(pokemonId: 25)])
}

/// Google nhận mọi URL: chứng minh `open` hỏi Google trước, rồi mới tới deeplink.
struct HandlesEverything: GoogleSignInProviding {
    func idToken() async -> GoogleIdTokenResult { .failed }
    func handle(_ url: URL) -> Bool { true }
}

@Test("a URL handled by Google sign-in does not navigate")
@MainActor func googleCallbackIsNotADeeplink() throws {
    let container = try makeContainer(onboarded: true, loggedIn: true, google: HandlesEverything())
    container.open(try #require(URL(string: "pokepoke-dev://pokemon/25")))
    #expect(container.router.homePath.isEmpty)
    #expect(container.router.selectedTab == .home)
    #expect(!container.router.isLoginPresented)
}

@Test("a URL not handled by Google navigates through the deeplink table")
@MainActor func deeplinkNavigates() throws {
    let container = try makeContainer(onboarded: true, loggedIn: true)
    container.open(try #require(URL(string: "pokepoke-dev://pokemon/25")))
    #expect(container.router.homePath == [.details(pokemonId: 25)])
}

@Test("details view model has the heart button and shares the favourites store with the Favourite tab")
@MainActor func detailsHeartSharesStore() async throws {
    let container = try makeContainer(onboarded: true, loggedIn: true)
    let details = container.makeDetailsViewModel(pokemonId: 25)
    #expect(details.showsFavouriteButton)
    #expect(container.favourite === container.favourite)  // lazy: một instance suốt đời container
    #expect(container.favourite.content == .loading)
    await container.favourites.sync()
    #expect(container.favourite.content == .empty)
}
