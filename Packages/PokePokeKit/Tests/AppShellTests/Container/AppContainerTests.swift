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
    // Chỗ duy nhất dựng `Repositories` cho test: thêm repository mới chỉ sửa ở đây.
    let repositories = Repositories(
        pokemon: FakePokemonRepository(), favourites: FakeFavouritesRepository(),
        auth: auth ?? FakeAuthRepository(session: loggedIn ? Fixtures.session() : nil),
        heartbeat: heartbeat, appConfig: appConfig, featureFlags: featureFlags, credit: credit, events: events,
        quiz: quiz, chat: chat, store: payments)
    return AppContainer(
        config: config, settings: AppSettings(store: store), repositories: repositories, google: google,
        notificationPermission: permission, backgroundTasks: backgroundTasks, exploreCards: exploreCards,
        device: DeviceEnvironment(osVersion: "27.0", deviceModel: "iPhone 17 (Simulator)"))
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
