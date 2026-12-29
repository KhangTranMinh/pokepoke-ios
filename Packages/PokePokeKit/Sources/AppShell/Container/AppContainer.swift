import AnalyticsDomain
import AppUpdateDomain
import AppearanceDomain
import AuthDomain
import CreditDomain
import FavouriteDomain
import FeatureAuth
import FeatureChatbot
import FeatureExplore
import FeatureFavourite
import FeatureHome
import FeatureMe
import FeaturePayment
import FlagDomain
import Foundation
import HeartbeatDomain
import InAppMessageDomain
import Navigation
import Networking
import OnboardingDomain
import PaymentDomain
import UIKit

/// Composition root: dựng mọi object bằng tay, giữ các object sống suốt app (store, router, ViewModel của tab).
@MainActor
public final class AppContainer {
    public let config: AppConfig
    public let settings: AppSettings
    public let router: Router
    public let favourites: FavouritesStore
    public let session: SessionStore
    let repositories: Repositories
    let google: any GoogleSignInProviding
    public let notificationPermission: any NotificationPermission
    public let heartbeat: HeartbeatScheduler
    public let update: AppUpdateStore
    public let featureFlags: FeatureFlagsStore
    public let credit: CreditStore
    public let events: EventTracker
    public let payments: PaymentStore
    let paymentAlerts: PaymentAlertPresenter
    public let appearance: AppearanceStore
    let appIcon: AppIconStore
    public let inAppMessage: InAppMessageStore
    let messagePreference: MessagePreferenceStore
    let lifecycle: AppLifecycle
    public let links: LinkOpener
    /// Client thật, cho trang nhúng gọi API thay (RewardsHost). Chỉ `live` gán; test dựng container bằng fake thì nil.
    public internal(set) var httpClient: HTTPClient?
    /// Thẻ của tab Explore. Test truyền thẻ giả.
    private let exploreCards: [ExploreCard]
    /// Hội thoại đang mở: giữ ở đây để không mất khi iPad / iPhone lớn đổi bố cục; bỏ khi rời màn chatbot.
    var chatbotViewModel: ChatbotViewModel?

    /// ViewModel của tab gốc: tạo một lần, giữ vị trí cuộn / dữ liệu khi đổi tab.
    public private(set) lazy var home = HomeViewModel(repository: repositories.pokemon, router: router)
    public private(set) lazy var explore = ExploreViewModel(
        cards: exploreCards, session: session, featureFlags: featureFlags, router: router)
    public private(set) lazy var favourite = FavouriteViewModel(session: session, favourites: favourites, router: router)

    public private(set) lazy var me = MeViewModel(
        session: session, featureFlags: featureFlags, credit: credit, payments: payments, appearance: appearance,
        events: events, messagePreference: messagePreference, router: router,
        appVersion: "\(config.appVersion) (\(config.buildNumber))",
        openSettings: {
            if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
        })

    /// Test dựng container với fake.
    init(
        config: AppConfig, settings: AppSettings, repositories: Repositories,
        google: any GoogleSignInProviding,
        notificationPermission: any NotificationPermission,
        usageSessionId: UsageSessionID = UsageSessionID(),
        backgroundTasks: any BackgroundTaskRunner = LiveBackgroundTaskRunner(),
        iconSwitcher: any AppIconSwitcher = LiveAppIconSwitcher(),
        eventsNow: @escaping @Sendable () -> Date = Date.init,
        featureFlagsNow: @escaping @Sendable () -> Date = Date.init,
        heartbeatNow: @escaping @Sendable () -> Date = Date.init,
        paymentSleep: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) },
        inAppMessageNow: @escaping @Sendable () -> Date = Date.init,
        inAppMessageSleep: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) },
        isPresenting: @escaping @MainActor () -> Bool = PresentationProbe.isPresenting,
        exploreCards: [ExploreCard] = ExploreCard.all,
        device: DeviceEnvironment = .current
    ) {
        self.config = config
        self.settings = settings
        self.repositories = repositories
        self.google = google
        self.notificationPermission = notificationPermission
        self.exploreCards = exploreCards
        heartbeat = HeartbeatScheduler(repository: repositories.heartbeat, now: heartbeatNow)
        update = AppUpdateStore(repository: repositories.appConfig, currentVersion: config.appVersion)
        let favourites = FavouritesStore(repository: repositories.favourites)
        let session = SessionStore(auth: repositories.auth, favourites: favourites)
        self.favourites = favourites
        self.session = session
        let flags = FeatureFlagsStore(repository: repositories.featureFlags, now: featureFlagsNow)
        featureFlags = flags
        let credit = CreditStore(repository: repositories.credit, userId: { session.session?.userId })
        self.credit = credit
        let payments = PaymentStore(
            repository: repositories.payment, credit: credit, userId: { session.session?.userId }, sleep: paymentSleep)
        self.payments = payments
        let appearance = AppearanceStore(
            repository: repositories.appearance, userId: { session.session?.userId },
            isEnabled: { flags.isEnabled(.appearance) })
        self.appearance = appearance
        payments.onPlanPayment = { Task { await appearance.refresh() } }
        let appIcon = AppIconStore(
            switcher: iconSwitcher, appearance: appearance, isSignedIn: { session.isLoggedIn },
            isEnabled: { flags.isEnabled(.appearance) })
        self.appIcon = appIcon
        appearance.onChange = { Task { await appIcon.sync() } }
        let events = EventTracker(
            repository: repositories.events, sessionId: usageSessionId,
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
        let update = update
        let inAppMessage = InAppMessageStore(
            repository: repositories.inAppMessage, userId: { session.session?.userId },
            isEnabled: { flags.isEnabled(.inAppMessage) },
            canPresent: {
                !update.isUpdateRequired && settings.onboardingCompleted && !router.isLoginPresented
                    && !router.isFeaturePausedPresented && !router.blocksInAppMessage
                    && payments.checkout == nil && payments.buyingProductId == nil && !isPresenting()
                    // Alert thanh toán đang chờ đi trước: không chồng hai thứ.
                    && payments.result == nil && payments.purchaseFailure == nil
            },
            now: inAppMessageNow, sleep: inAppMessageSleep)
        self.inAppMessage = inAppMessage
        paymentAlerts = PaymentAlertPresenter(
            payments: payments,
            canPresent: {
                !update.isUpdateRequired && settings.onboardingCompleted && !router.isLoginPresented
                    && !router.isFeaturePausedPresented && payments.checkout == nil && payments.buyingProductId == nil
                    && inAppMessage.presented == nil && !isPresenting()
            },
            canStay: { !update.isUpdateRequired })
        let messagePreference = MessagePreferenceStore(repository: repositories.inAppMessage)
        self.messagePreference = messagePreference
        lifecycle = AppLifecycle(
            config: config, settings: settings, session: session, payments: payments, appearance: appearance,
            appIcon: appIcon, inAppMessage: inAppMessage, update: update,
            featureFlags: flags, events: events, heartbeat: heartbeat,
            notificationPermission: notificationPermission, backgroundTasks: backgroundTasks, device: device)
        links = LinkOpener(config: config, google: google, router: router, events: events)
        flags.onChange = { [weak router] in
            router?.featuresChanged()
            events.availabilityChanged()
            Task { await appearance.refresh() }  // cờ `appearance` vừa bật
            inAppMessage.flagsChanged()
            Task { await inAppMessage.load() }
        }
        session.onUserChange = { [weak self, weak router] in
            self?.chatbotViewModel = nil
            credit.userChanged()
            payments.userChanged()
            appearance.userChanged()
            inAppMessage.userChanged()
            messagePreference.userChanged()
            Task { await payments.refresh() }
            Task { await appearance.refresh() }
            Task { await inAppMessage.load() }
            if !session.isLoggedIn {
                // Mất phiên khi trang nhúng đang hiện: gỡ trang và hiện Login (phase3.md §4).
                let lostOnPage = router?.isEmbeddedPageShown == true
                router?.signedOut()
                if lostOnPage { router?.presentLogin() }
                events.startSession()  // sau đăng xuất là phiên sử dụng mới (api.md §15.2)
            }
            flags.reload()
        }
    }
}
