import AnalyticsDomain
import AppUpdateDomain
import AuthDomain
import ChatDomain
import CreditDomain
import Domain
import FavouriteDomain
import FeatureAuth
import FeatureChat
import FeatureCredit
import FeatureDetails
import FeatureExplore
import FeatureFavourite
import FeatureHome
import FeatureOnboarding
import FeatureProfile
import FeatureQuiz
import FeatureShop
import FlagDomain
import Foundation
import HeartbeatDomain
import Localization
import Navigation
import Networking
import OnboardingDomain
import QuizDomain
import ShopDomain
import Types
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
    public let events: EventTracker
    public let payments: PaymentStore
    /// Client thật, cho trang nhúng gọi API thay (RewardsHost). Chỉ `live` gán; test dựng container bằng fake thì nil.
    public internal(set) var httpClient: HTTPClient?
    /// Thẻ của tab Explore. Test truyền thẻ giả.
    private let exploreCards: [ExploreCard]
    private let creditRepository: any CreditRepository
    private let quizRepository: any QuizRepository
    private let chatRepository: any ChatRepository
    private let storeRepository: any StoreRepository
    /// Hội thoại đang mở: giữ ở đây để không mất khi iPad / iPhone lớn đổi bố cục; bỏ khi rời màn chat.
    private var chatViewModel: ChatViewModel?
    private let backgroundTasks: any BackgroundTaskRunner
    /// Màn đã ghi `screen_viewed` gần nhất: SwiftUI dựng lại view hay quay lại từ nền không ghi lại.
    private var lastScreen: VisibleScreen?
    private let device: DeviceEnvironment

    /// ViewModel của tab gốc: tạo một lần, giữ vị trí cuộn / dữ liệu khi đổi tab.
    public private(set) lazy var home = HomeViewModel(repository: pokemon, router: router)
    public private(set) lazy var explore = ExploreViewModel(
        cards: exploreCards, session: session, featureFlags: featureFlags, router: router)
    public private(set) lazy var favourite = FavouriteViewModel(session: session, favourites: favourites, router: router)

    public private(set) lazy var profile = ProfileViewModel(
        session: session, featureFlags: featureFlags, credit: credit, payments: payments, events: events,
        router: router,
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
        eventRepository: any EventRepository,
        quizRepository: any QuizRepository,
        chatRepository: any ChatRepository,
        storeRepository: any StoreRepository,
        usageSessionId: UsageSessionID = UsageSessionID(),
        backgroundTasks: any BackgroundTaskRunner = LiveBackgroundTaskRunner(),
        eventsNow: @escaping @Sendable () -> Date = Date.init,
        featureFlagsNow: @escaping @Sendable () -> Date = Date.init,
        heartbeatNow: @escaping @Sendable () -> Date = Date.init,
        paymentSleep: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) },
        exploreCards: [ExploreCard] = ExploreCard.all,
        device: DeviceEnvironment = .current
    ) {
        self.config = config
        self.settings = settings
        self.pokemon = pokemon
        self.google = google
        self.notificationPermission = notificationPermission
        self.device = device
        self.backgroundTasks = backgroundTasks
        self.exploreCards = exploreCards
        heartbeat = HeartbeatScheduler(repository: heartbeatRepository, now: heartbeatNow)
        update = AppUpdateStore(repository: appConfigRepository, currentVersion: config.appVersion)
        let favourites = FavouritesStore(repository: favouritesRepository)
        let session = SessionStore(auth: auth, favourites: favourites)
        self.favourites = favourites
        self.session = session
        let flags = FeatureFlagsStore(repository: featureFlagsRepository, now: featureFlagsNow)
        featureFlags = flags
        self.creditRepository = creditRepository
        self.quizRepository = quizRepository
        self.chatRepository = chatRepository
        self.storeRepository = storeRepository
        let credit = CreditStore(repository: creditRepository, userId: { session.session?.userId })
        self.credit = credit
        let payments = PaymentStore(
            repository: storeRepository, credit: credit, userId: { session.session?.userId }, sleep: paymentSleep)
        self.payments = payments
        let events = EventTracker(
            repository: eventRepository, sessionId: usageSessionId,
            availability: {
                if flags.isEnabled(.eventTracking) { return .on }
                return flags.isUnknown(.eventTracking) ? .unknown : .off
            },
            userId: { session.session?.userId }, now: eventsNow)
        self.events = events
        let router = Router(
            isLoggedIn: { session.isLoggedIn }, isOnboardingCompleted: { settings.onboardingCompleted },
            isFeatureEnabled: { flags.isEnabled($0) }, waitForFeatures: { await flags.waitForPendingLoad() },
            isTabAvailable: { tab in
                tab != .explore || exploreCards.contains { $0.isVisible { flags.isEnabled($0) } }
            })
        self.router = router
        flags.onChange = { [weak router] in
            router?.featuresChanged()
            events.availabilityChanged()
        }
        session.onUserChange = { [weak self, weak router] in
            self?.chatViewModel = nil
            credit.userChanged()
            payments.userChanged()
            Task { await payments.refresh() }
            if !session.isLoggedIn {
                // Mất phiên khi trang nhúng đang hiện: gỡ trang và hiện Login (phase3.md §4).
                let lostOnPage = router?.isRewardsShown == true
                router?.signedOut()
                if lostOnPage { router?.presentLogin() }
                events.startSession()  // sau đăng xuất là phiên sử dụng mới (api.md §15.2)
            }
            flags.reload()
        }
    }

    /// RootView `.task`: việc lúc khởi động.
    func start() async {
        async let payment: Void = payments.refresh()  // thanh toán còn chờ từ lần chạy trước
        await session.start()
        await payment
    }

    /// RootView `.task` riêng: chạy song song `start()`, không chặn UI.
    func checkForUpdate() async { await update.check() }

    /// Màn đang hiện đổi (RootView); nil = không ghi (màn bắt buộc cập nhật).
    func screenChanged(_ screen: VisibleScreen?) {
        guard let screen, !screen.isPending, screen != lastScreen else { return }
        lastScreen = screen
        events.screenViewed(screen.screen, pokemonId: screen.pokemonId)
    }

    /// Xuống nền: gửi sự kiện, xin thêm thời gian để request kịp xong.
    func enterBackground() {
        events.enterBackground()
        let events = events
        backgroundTasks.run { await events.flush() }
    }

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

    /// Tạo mới mỗi lần mở quiz.
    func makeQuizViewModel() -> QuizViewModel {
        QuizViewModel(
            repository: quizRepository, session: session, credit: credit, featureFlags: featureFlags, router: router)
    }

    /// Tạo mới mỗi lần mở màn nạp.
    func makeStoreViewModel() -> ShopViewModel {
        ShopViewModel(
            repository: storeRepository, payments: payments, session: session, credit: credit,
            featureFlags: featureFlags)
    }

    /// Tạo mới mỗi lần mở lịch sử giao dịch.
    func makeTransactionsViewModel() -> TransactionsViewModel {
        TransactionsViewModel(repository: storeRepository, session: session)
    }

    /// Nút nổi: cờ chatbot bật và tab đang ở gốc (bàn phím do View xét). Chưa đăng nhập vẫn hiện.
    func showsChatButton(in tab: AppTab) -> Bool {
        featureFlags.isEnabled(.chatbot) && router.path(tab).isEmpty
    }

    /// Cùng một hội thoại cho tới khi rời màn chat hoặc đổi user.
    func currentChatViewModel() -> ChatViewModel {
        if let chatViewModel, chatViewModel.owner == session.session?.userId { return chatViewModel }
        let new = ChatViewModel(
            repository: chatRepository, session: session, credit: credit, featureFlags: featureFlags, router: router)
        chatViewModel = new
        return new
    }

    var isChatOpen: Bool { AppTab.allCases.contains { router.path($0).contains(.chat) } }

    /// RootView gọi khi `isChatOpen` đổi: mở lại là hội thoại trống.
    func chatOpenChanged() {
        if !isChatOpen { chatViewModel = nil }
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
        events.pushOpened(topic: "random-pokemon-\(config.envName)")  // api.md §10.1
        open(url)
    }
}
