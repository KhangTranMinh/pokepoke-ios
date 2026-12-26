import AnalyticsData
import AnalyticsDomain
import AppData
import AppUpdateData
import AuthData
import ChatData
import CreditData
import FavouriteData
import FeatureAuth
import FlagData
import Foundation
import HeartbeatData
import Localization
import Navigation
import Networking
import OnboardingDomain
import QuizData
import ServerRules
import ShopData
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
        // File chung của các bản trước (mỗi feature giờ một store riêng): không còn ai đọc.
        for name in ["default.store", "default.store-shm", "default.store-wal"] {
            try? FileManager.default.removeItem(at: URL.applicationSupportDirectory.appending(path: name))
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
        let unauthorized = UnauthorizedRelay()
        let refreshRelay = TokenRefreshRelay()
        let updateRequired = UpdateRequiredRelay()
        let featureDisabled = FeatureDisabledRelay()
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
            onUnauthorized: { token in await unauthorized.notify(token) },
            refresh: { await refreshRelay.refresh($0) },
            errorRules: .server(
                onUpdateRequired: { await updateRequired.notify($0) },
                onFeatureDisabled: { await featureDisabled.notify($0) })
        )
        let auth = AuthRepositoryImpl(client: client, secure: secure, tokens: tokens)
        refreshRelay.set { await auth.refreshTokens(expired: $0) }
        let container = AppContainer(
            config: config,
            settings: AppSettings(store: defaults),
            pokemon: PokemonRepositoryImpl(client: client, container: pokemonStore),
            favouritesRepository: FavouritesRepositoryImpl(client: client, container: favouriteStore),
            auth: auth,
            google: google,
            // UI test: không hiện hộp thoại quyền của hệ thống (nó chặn UI test sau onboarding).
            notificationPermission: resetForUITest ? UITestNotificationPermission() : LiveNotificationPermission(),
            heartbeatRepository: HeartbeatRepositoryImpl(client: client, store: defaults),
            appConfigRepository: AppConfigRepositoryImpl(client: client),
            featureFlagsRepository: FeatureFlagsRepositoryImpl(client: client, store: defaults),
            creditRepository: CreditRepositoryImpl(client: client, store: defaults),
            eventRepository: EventRepositoryImpl(client: client, store: defaults, container: analyticsStore),
            quizRepository: QuizRepositoryImpl(client: client),
            chatRepository: ChatRepositoryImpl(client: client),
            storeRepository: StoreRepositoryImpl(client: client, store: defaults),
            usageSessionId: usageSessionId
        )
        container.httpClient = client
        let session = container.session
        unauthorized.set { token in await session.handleUnauthorized(token: token) }
        updateRequired.connect(to: container.update)
        let flags = container.featureFlags
        featureDisabled.set { key in await flags.disable(key: key) }
        return container
    }
}

/// UI test (`-uitest-reset`): không bao giờ hiện hộp thoại hệ thống, nếu không nó chặn mọi UI test sau onboarding.
private struct UITestNotificationPermission: NotificationPermission {
    func request() async {}
    func isAuthorized() async -> Bool { false }
}
