import AppState
import Core
import Domain
import FeatureAuth
import FeatureCredit
import FeatureDetails
import FeatureFavourite
import FeatureHome
import FeatureOnboarding
import FeatureProfile
import Foundation
import Localization
import Navigation
import Networking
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
    public let update: AppUpdateStore
    public let featureFlags: FeatureFlagsStore
    public let credit: CreditStore
    private let creditRepository: any CreditRepository
    private let device: DeviceEnvironment

    /// ViewModel của tab gốc: tạo một lần, giữ vị trí cuộn / dữ liệu khi đổi tab.
    public private(set) lazy var home = HomeViewModel(repository: pokemon, router: router)
    public private(set) lazy var favourite = FavouriteViewModel(session: session, favourites: favourites, router: router)

    public private(set) lazy var profile = ProfileViewModel(
        session: session, featureFlags: featureFlags, credit: credit, router: router,
        appVersion: "\(config.appVersion) (\(config.buildNumber))",
        openSettings: {
            if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
        })

    /// Test dựng container với fake.
    public init(
        config: AppConfig, settings: AppSettings, pokemon: any PokemonRepository,
        favouritesRepository: any FavouritesRepository, auth: any AuthRepository,
        google: any GoogleSignInProviding,
        notificationPermission: any NotificationPermission,
        heartbeatRepository: any HeartbeatRepository,
        appConfigRepository: any AppConfigRepository,
        featureFlagsRepository: any FeatureFlagsRepository,
        creditRepository: any CreditRepository,
        featureFlagsNow: @escaping @Sendable () -> Date = Date.init,
        heartbeatNow: @escaping @Sendable () -> Date = Date.init,
        device: DeviceEnvironment = .current
    ) {
        self.config = config
        self.settings = settings
        self.pokemon = pokemon
        self.google = google
        self.notificationPermission = notificationPermission
        self.device = device
        heartbeat = HeartbeatScheduler(repository: heartbeatRepository, now: heartbeatNow)
        update = AppUpdateStore(repository: appConfigRepository, currentVersion: config.appVersion)
        let favourites = FavouritesStore(repository: favouritesRepository)
        let session = SessionStore(auth: auth, favourites: favourites)
        self.favourites = favourites
        self.session = session
        let flags = FeatureFlagsStore(repository: featureFlagsRepository, now: featureFlagsNow)
        featureFlags = flags
        self.creditRepository = creditRepository
        let credit = CreditStore(repository: creditRepository, userId: { session.session?.userId })
        self.credit = credit
        let router = Router(
            isLoggedIn: { session.isLoggedIn }, isOnboardingCompleted: { settings.onboardingCompleted },
            isFeatureEnabled: { flags.isEnabled($0) }, waitForFeatures: { await flags.waitForPendingLoad() })
        self.router = router
        flags.onChange = { [weak router] in router?.featuresChanged() }
        session.onUserChange = { [weak router] in
            credit.userChanged()
            if !session.isLoggedIn { router?.signedOut() }
            flags.reload()
        }
    }

    /// RootView `.task`: việc lúc khởi động.
    func start() async { await session.start() }

    /// RootView `.task` riêng: chạy song song `start()`, không chặn UI.
    func checkForUpdate() async { await update.check() }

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

    /// Tạo mới mỗi lần mở lịch sử credit.
    func makeCreditHistoryViewModel() -> CreditHistoryViewModel {
        CreditHistoryViewModel(repository: creditRepository, session: session)
    }

    /// Tạo mới mỗi lần mở Details (có nút tim vì truyền `favourites`).
    func makeDetailsViewModel(pokemonId: Int) -> DetailsViewModel {
        DetailsViewModel(pokemonId: pokemonId, repository: pokemon, favourites: favourites, router: router)
    }

    /// Xin quyền notification đúng một lần (navigation.md §3): chỉ khi đã xong onboarding và chưa từng hỏi.
    /// Đặt cờ dù người dùng đồng ý hay từ chối; không hỏi lại.
    func requestNotificationPermissionIfNeeded() async {
        guard settings.onboardingCompleted, !settings.notificationPermissionAsked else { return }
        settings.notificationPermissionAsked = true  // đặt trước khi await: gọi chồng (task chạy lại) không hỏi hai lần
        await notificationPermission.request()
    }

    /// URL từ `.onOpenURL` (deeplink) hoặc notification.
    public func open(_ url: URL) {
        if google.handle(url) { return }  // callback đăng nhập Google, không phải deeplink
        guard let link = DeepLinkParser.parse(url, scheme: config.deeplinkScheme),
            let destination = DeepLinkParser.destination(for: link)
        else { return }
        router.open(destination)
    }

    /// Payload notification hợp lệ → "<scheme>://pokemon/<id>" qua đường deeplink.
    public func openNotification(_ fields: [String: String]) {
        guard let id = RandomPokemonPush.pokemonId(from: fields),
            let url = DeepLinkParser.pokemonURL(id: id, scheme: config.deeplinkScheme)
        else { return }
        open(url)
    }
}
