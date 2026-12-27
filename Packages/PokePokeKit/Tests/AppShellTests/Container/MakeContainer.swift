import AnalyticsDomain
import AppUpdateDomain
import AppearanceDomain
import ChatbotDomain
import CreditDomain
import FeatureAuth
import FeatureExplore
import FlagDomain
import Foundation
import HeartbeatDomain
import InAppMessageDomain
import Navigation
import OnboardingDomain
import PaymentDomain
import QuizDomain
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
    chatbot: any ChatbotRepository = FakeChatbotRepository(),
    payments: any PaymentRepository = FakePaymentRepository(),
    appearance: any AppearanceRepository = FakeAppearanceRepository(),
    backgroundTasks: any BackgroundTaskRunner = LiveBackgroundTaskRunner(),
    iconSwitcher: any AppIconSwitcher = FakeAppIconSwitcher(),
    inAppMessage: any InAppMessageRepository = FakeInAppMessageRepository(),
    isPresenting: @escaping @MainActor () -> Bool = { false },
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
        quiz: quiz, chatbot: chatbot, payment: payments, appearance: appearance, inAppMessage: inAppMessage)
    return AppContainer(
        config: config, settings: AppSettings(store: store), repositories: repositories, google: google,
        notificationPermission: permission, backgroundTasks: backgroundTasks, iconSwitcher: iconSwitcher, isPresenting: isPresenting,
        exploreCards: exploreCards,
        device: DeviceEnvironment(osVersion: "27.0", deviceModel: "iPhone 17 (Simulator)"))
}
