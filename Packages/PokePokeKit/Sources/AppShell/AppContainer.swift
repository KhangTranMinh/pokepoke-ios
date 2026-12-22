import AppData
import AppState
import Core
import Domain
import FeatureAuth
import FeatureDetails
import FeatureFavourite
import FeatureHome
import FeatureOnboarding
import FeatureProfile
import Foundation
import Localization
import Navigation
import Networking
import SwiftData
import Synchronization
import UIKit

/// Composition root: dựng mọi object bằng tay, giữ các object sống suốt app (store, router, ViewModel của tab).
@MainActor
public final class AppContainer {
    public let config: AppConfig
    public let settings: AppSettings
    public let router: Router
    public let favourites: FavouritesStore
    public let session: SessionStore
    let pokemon: any PokemonRepository
    let google: any GoogleSignInProviding
    public let notificationPermission: any NotificationPermission
    public let heartbeat: HeartbeatScheduler
    private let device: DeviceEnvironment

    /// ViewModel của tab gốc: tạo một lần, giữ vị trí cuộn / dữ liệu khi đổi tab.
    public private(set) lazy var home = HomeViewModel(repository: pokemon, router: router)
    public private(set) lazy var favourite = FavouriteViewModel(session: session, favourites: favourites, router: router)

    public private(set) lazy var profile = ProfileViewModel(
        session: session, router: router, appVersion: "\(config.appVersion) (\(config.buildNumber))",
        openSettings: {
            if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
        })

    /// Test dựng container với fake.
    public init(config: AppConfig, settings: AppSettings, pokemon: any PokemonRepository,
                favouritesRepository: any FavouritesRepository, auth: any AuthRepository,
                google: any GoogleSignInProviding,
                notificationPermission: any NotificationPermission = NoNotificationPermission(),
                heartbeatRepository: any HeartbeatRepository = NoHeartbeatRepository(),
                heartbeatNow: @escaping @Sendable () -> Date = Date.init,
                device: DeviceEnvironment = .current) {
        self.config = config
        self.settings = settings
        self.pokemon = pokemon
        self.google = google
        self.notificationPermission = notificationPermission
        self.device = device
        heartbeat = HeartbeatScheduler(repository: heartbeatRepository, now: heartbeatNow)
        let favourites = FavouritesStore(repository: favouritesRepository)
        let session = SessionStore(auth: auth, favourites: favourites)
        self.favourites = favourites
        self.session = session
        router = Router(isLoggedIn: { session.isLoggedIn }, isOnboardingCompleted: { settings.onboardingCompleted })
    }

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
        let database: ModelContainer
        do {
            database = try AppDatabase.makeContainer(inMemory: resetForUITest)
        } catch {
            preconditionFailure("Không tạo được SwiftData store: \(error)")
        }
        let tokens = TokenStore(secure: secure)
        let unauthorized = UnauthorizedRelay()
        let refreshRelay = TokenRefreshRelay()
        let deviceName = ClientHeaders.deviceName(model: UIDevice.current.model)
        let client = HTTPClient(
            baseURL: config.baseURL,
            transport: wrapTransport(URLSessionTransport()),
            headers: { ClientHeaders.make(language: L10n.language, deviceName: deviceName) },
            token: { tokens.current },
            onUnauthorized: { token in await unauthorized.notify(token) },
            refresh: { await refreshRelay.refresh($0) }
        )
        let auth = AuthRepositoryImpl(client: client, secure: secure, tokens: tokens)
        refreshRelay.set { await auth.refreshTokens(expired: $0) }
        let container = AppContainer(
            config: config,
            settings: AppSettings(store: defaults),
            pokemon: PokemonRepositoryImpl(client: client, container: database),
            favouritesRepository: FavouritesRepositoryImpl(client: client, container: database),
            auth: auth,
            google: google,
            // UI test: không hiện hộp thoại quyền của hệ thống (nó chặn UI test sau onboarding).
            notificationPermission: resetForUITest ? NoNotificationPermission() : LiveNotificationPermission(),
            heartbeatRepository: HeartbeatRepositoryImpl(client: client, store: defaults)
        )
        let session = container.session
        unauthorized.set { token in await session.handleUnauthorized(token: token) }
        return container
    }

    /// RootView `.task`: việc lúc khởi động.
    func start() async { await session.start() }

    /// Heartbeat (api.md §11.2): RootView gọi khi app `.active` và khi user đổi (đăng nhập / đăng xuất).
    /// Scheduler tự bỏ qua nếu cùng signature trong vòng 15 phút.
    func sendHeartbeatIfNeeded() async {
        let info = HeartbeatDeviceInfo(
            flavor: config.envName, appVersion: config.appVersion, buildNumber: config.buildNumber,
            osVersion: device.osVersion, deviceModel: device.deviceModel, locale: L10n.language,
            pushEnabled: await notificationPermission.isAuthorized())
        await heartbeat.trigger(info: info, userId: session.session?.userId)
    }

    func makeOnboardingViewModel() -> OnboardingViewModel { OnboardingViewModel(settings: settings, router: router) }
    func makeLoginViewModel() -> LoginViewModel { LoginViewModel(session: session, google: google, router: router) }

    /// Tạo mới mỗi lần mở Sessions.
    func makeSessionsViewModel() -> SessionsViewModel { SessionsViewModel(session: session) }

    /// Tạo mới mỗi lần mở Details (có nút tim vì truyền `favourites`).
    func makeDetailsViewModel(pokemonId: Int) -> DetailsViewModel {
        DetailsViewModel(pokemonId: pokemonId, repository: pokemon, favourites: favourites, router: router)
    }

    /// Xin quyền notification đúng một lần (navigation.md §3): chỉ khi đã xong onboarding và chưa từng hỏi.
    /// Đặt cờ dù người dùng đồng ý hay từ chối; không hỏi lại.
    func requestNotificationPermissionIfNeeded() async {
        guard settings.onboardingCompleted, !settings.notificationPermissionAsked else { return }
        settings.notificationPermissionAsked = true      // đặt trước khi await: gọi chồng (task chạy lại) không hỏi hai lần
        await notificationPermission.request()
    }

    /// URL từ `.onOpenURL` (deeplink) hoặc notification.
    public func open(_ url: URL) {
        if google.handle(url) { return }                 // callback đăng nhập Google, không phải deeplink
        guard let link = DeepLinkParser.parse(url, scheme: config.deeplinkScheme),
              let destination = DeepLinkParser.destination(for: link) else { return }
        router.open(destination)
    }

    /// Payload notification hợp lệ → "<scheme>://pokemon/<id>" qua đường deeplink.
    public func openNotification(_ fields: [String: String]) {
        guard let id = RandomPokemonPush.pokemonId(from: fields),
              let url = DeepLinkParser.pokemonURL(id: id, scheme: config.deeplinkScheme) else { return }
        open(url)
    }
}

/// HTTPClient được tạo trước SessionStore → chuyển tiếp 401 qua hộp này.
final class UnauthorizedRelay: Sendable {
    private let handler = Mutex<(@Sendable (String) async -> Void)?>(nil)
    func set(_ handler: @escaping @Sendable (String) async -> Void) { self.handler.withLock { $0 = handler } }
    func notify(_ token: String) async { await handler.withLock { $0 }?(token) }
}

/// Giá trị phụ thuộc UIKit của heartbeat; test truyền giá trị cố định.
public struct DeviceEnvironment: Sendable {
    public let osVersion: String
    public let deviceModel: String
    public init(osVersion: String, deviceModel: String) { self.osVersion = osVersion; self.deviceModel = deviceModel }

    @MainActor public static var current: DeviceEnvironment {
        DeviceEnvironment(osVersion: UIDevice.current.systemVersion,
                          deviceModel: ClientHeaders.deviceName(model: UIDevice.current.model))
    }
}

/// Container dựng bằng tay trong test không gửi heartbeat thật.
public struct NoHeartbeatRepository: HeartbeatRepository {
    public init() {}
    public func installationId() async -> String { "none" }
    public func lastSent() async -> HeartbeatRecord? { nil }
    public func send(_ info: HeartbeatDeviceInfo, installationId: String) async throws(AppError) {}
    public func saveLastSent(_ record: HeartbeatRecord) async {}
}

/// Như `UnauthorizedRelay`: HTTPClient được tạo trước `AuthRepositoryImpl` → chuyển tiếp refresh qua hộp này.
final class TokenRefreshRelay: Sendable {
    private let handler = Mutex<(@Sendable (String) async -> TokenRefreshResult)?>(nil)
    func set(_ handler: @escaping @Sendable (String) async -> TokenRefreshResult) { self.handler.withLock { $0 = handler } }
    func refresh(_ token: String) async -> TokenRefreshResult {
        guard let handler = handler.withLock({ $0 }) else { return .loggedOut }
        return await handler(token)
    }
}
