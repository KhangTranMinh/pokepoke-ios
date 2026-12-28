import AnalyticsData
import AnalyticsDomain
import AppUpdateData
import AppearanceData
import AuthData
import ChatbotData
import CreditData
import FavouriteData
import FeatureAuth
import FlagData
import Foundation
import HeartbeatData
import InAppMessageData
import Localization
import Navigation
import Networking
import OnboardingDomain
import PaymentData
import PokemonData
import QuizData
import ServerRules
import Storage
import SwiftData
import UIKit

extension AppContainer {
    /// App target gọi. `wrapTransport`: debug tool bọc transport để ghi network log (Dev / QA).
    public static func live(
        google: any GoogleSignInProviding,
        arguments: [String] = ProcessInfo.processInfo.arguments,
        wrapTransport: @MainActor (any HTTPTransport) -> any HTTPTransport = { $0 }
    ) -> AppContainer {
        // Ảnh: AsyncImage dùng URLCache.shared (plan.md §6).
        URLCache.shared = URLCache(memoryCapacity: 50_000_000, diskCapacity: 200_000_000)
        let config = AppConfig.fromInfoPlist()
        let bundleId = Bundle.main.bundleIdentifier ?? "pokepoke"
        let secure = KeychainStore(service: "\(bundleId).auth")
        let defaults = UserDefaultsStore()
        let resetForUITest = arguments.contains("-uitest-reset")
        if resetForUITest { UserDefaults.standard.removePersistentDomain(forName: bundleId) }
        // Keychain còn lại sau khi gỡ app → lần chạy đầu sau khi cài: xóa (plan.md §7).
        if defaults.string(AppSettings.Keys.installed) == nil {
            try? secure.removeAll()
            defaults.set("true", AppSettings.Keys.installed)
        }
        let pokemonStore: ModelContainer
        let favouriteStore: ModelContainer
        let analyticsStore: ModelContainer
        do {
            pokemonStore = try PokemonDatabase.makeContainer(inMemory: resetForUITest)
            favouriteStore = try FavouriteDatabase.makeContainer(inMemory: resetForUITest)
            analyticsStore = try AnalyticsDatabase.makeContainer(inMemory: resetForUITest)
        } catch {
            preconditionFailure("Không tạo được SwiftData store: \(error)")
        }
        let tokens = TokenStore(secure: secure)
        let handlers = HTTPClientHandlers()
        // Sinh id (nếu chưa có) trước request đầu tiên: header và heartbeat luôn cùng một giá trị.
        _ = HeartbeatRepositoryImpl.installationId(in: defaults)
        let deviceName = ClientHeaders.deviceName(model: UIDevice.current.model)
        let usageSessionId = UsageSessionID()
        let client = HTTPClient(
            baseURL: config.baseURL,
            transport: wrapTransport(URLSessionTransport()),
            headers: {
                ClientHeaders.make(
                    language: L10n.language, deviceName: deviceName, appVersion: config.appVersion,
                    installationId: HeartbeatRepositoryImpl.installationId(in: defaults),
                    sessionId: usageSessionId.current)
            },
            token: { tokens.current },
            onUnauthorized: { await handlers.unauthorized($0) },
            refresh: { await handlers.refresh($0) },
            errorRules: .server(
                onUpdateRequired: { await handlers.updateRequired($0) },
                onFeatureDisabled: { await handlers.featureDisabled($0) },
                onInAppMessagePending: { await handlers.inAppMessagePending(()) })
        )
        let auth = AuthRepositoryImpl(client: client, secure: secure, tokens: tokens)
        handlers.refresh.set { await auth.refreshTokens(expired: $0) }
        let repositories = Repositories(
            pokemon: PokemonRepositoryImpl(client: client, container: pokemonStore),
            favourites: FavouritesRepositoryImpl(client: client, container: favouriteStore),
            auth: auth,
            heartbeat: HeartbeatRepositoryImpl(client: client, store: defaults),
            appConfig: AppConfigRepositoryImpl(client: client),
            featureFlags: FeatureFlagsRepositoryImpl(client: client, store: defaults),
            credit: CreditRepositoryImpl(client: client, store: defaults),
            events: EventRepositoryImpl(client: client, store: defaults, container: analyticsStore),
            quiz: QuizRepositoryImpl(client: client),
            chatbot: ChatbotRepositoryImpl(client: client),
            payment: PaymentRepositoryImpl(client: client, store: defaults),
            appearance: AppearanceRepositoryImpl(client: client, store: defaults),
            inAppMessage: InAppMessageRepositoryImpl(client: client, store: defaults))
        let container = AppContainer(
            config: config,
            settings: AppSettings(store: defaults),
            repositories: repositories,
            google: google,
            // UI test: không hiện hộp thoại quyền của hệ thống (nó chặn UI test sau onboarding).
            notificationPermission: resetForUITest ? UITestNotificationPermission() : LiveNotificationPermission(),
            usageSessionId: usageSessionId
        )
        container.httpClient = client
        handlers.connect(to: container)
        return container
    }
}

/// UI test (`-uitest-reset`): không bao giờ hiện hộp thoại hệ thống, nếu không nó chặn mọi UI test sau onboarding.
private struct UITestNotificationPermission: NotificationPermission {
    func request() async {}
    func isAuthorized() async -> Bool { false }
}
