import AnalyticsDomain
import AppUpdateDomain
import AppearanceDomain
import AuthDomain
import FlagDomain
import HeartbeatDomain
import InAppMessageDomain
import Localization
import Navigation
import OnboardingDomain
import PaymentDomain

/// Việc theo vòng đời app, RootView gọi: khởi động, kiểm tra cập nhật, lên / xuống nền, heartbeat,
/// ghi màn đang xem, xin quyền notification.
@MainActor
final class AppLifecycle {
    private let config: AppConfig
    private let settings: AppSettings
    private let session: SessionStore
    private let payments: PaymentStore
    private let appearance: AppearanceStore
    private let appIcon: AppIconStore
    private let inAppMessage: InAppMessageStore
    private let update: AppUpdateStore
    private let featureFlags: FeatureFlagsStore
    private let events: EventTracker
    private let heartbeat: HeartbeatScheduler
    private let notificationPermission: any NotificationPermission
    private let backgroundTasks: any BackgroundTaskRunner
    private let device: DeviceEnvironment
    /// Màn đã ghi `screen_viewed` gần nhất: SwiftUI dựng lại view hay quay lại từ nền không ghi lại.
    private var lastScreen: VisibleScreen?

    init(
        config: AppConfig, settings: AppSettings, session: SessionStore, payments: PaymentStore,
        appearance: AppearanceStore, appIcon: AppIconStore, inAppMessage: InAppMessageStore,
        update: AppUpdateStore, featureFlags: FeatureFlagsStore, events: EventTracker,
        heartbeat: HeartbeatScheduler,
        notificationPermission: any NotificationPermission, backgroundTasks: any BackgroundTaskRunner,
        device: DeviceEnvironment
    ) {
        self.config = config
        self.settings = settings
        self.session = session
        self.payments = payments
        self.appearance = appearance
        self.appIcon = appIcon
        self.inAppMessage = inAppMessage
        self.update = update
        self.featureFlags = featureFlags
        self.events = events
        self.heartbeat = heartbeat
        self.notificationPermission = notificationPermission
        self.backgroundTasks = backgroundTasks
        self.device = device
    }

    /// RootView `.task`: việc lúc khởi động.
    func start() async {
        async let payment: Void = payments.refresh()  // thanh toán còn chờ từ lần chạy trước
        async let look = appearance.refresh()  // bản lưu đã vẽ; hỏi lại quyền lợi
        await session.start()
        await payment
        _ = await look
    }

    /// RootView `.task` riêng: chạy song song `start()`, không chặn UI.
    func checkForUpdate() async { await update.check() }

    /// RootView gọi khi scene `.active` (cả lúc mở app); mỗi việc một `Task`, không chờ nhau.
    func enterForeground() {
        events.enterForeground()
        appIcon.becameActive()
        Task { await appIcon.sync() }
        inAppMessage.becameActive()
        Task { await inAppMessage.load() }
        Task { await sendHeartbeatIfNeeded() }
        Task { await featureFlags.refreshIfStale() }
        Task { await payments.refresh() }
        Task { await appearance.refresh() }
    }

    /// Scene `.inactive`: chưa xuống nền nhưng không đổi icon lúc này.
    func resignActive() {
        appIcon.resignedActive()
        inAppMessage.resignedActive()
    }

    /// Xuống nền: gửi sự kiện, xin thêm thời gian để request kịp xong.
    func enterBackground() {
        events.enterBackground()
        appIcon.enteredBackground()
        inAppMessage.enteredBackground()
        let events = events
        backgroundTasks.run { await events.flush() }
    }

    /// Heartbeat (api.md §11.2): gọi khi app `.active` và khi user đổi (đăng nhập / đăng xuất).
    /// Scheduler tự bỏ qua nếu cùng signature trong vòng 15 phút.
    func sendHeartbeatIfNeeded() async {
        let info = HeartbeatDeviceInfo(
            flavor: config.envName, appVersion: config.appVersion, buildNumber: config.buildNumber,
            osVersion: device.osVersion, deviceModel: device.deviceModel, locale: L10n.language,
            pushEnabled: await notificationPermission.isAuthorized())
        await heartbeat.trigger(info: info, userId: session.session?.userId)
    }

    /// Màn đang hiện đổi (RootView); nil = không ghi (màn bắt buộc cập nhật).
    func screenChanged(_ screen: VisibleScreen?) {
        guard let screen, !screen.isPending, screen != lastScreen else { return }
        lastScreen = screen
        events.screenViewed(screen.screen, pokemonId: screen.pokemonId)
    }

    /// Xin quyền notification đúng một lần (navigation.md §3): chỉ khi đã xong onboarding và chưa từng hỏi.
    /// Đặt cờ dù người dùng đồng ý hay từ chối; không hỏi lại.
    func requestNotificationPermissionIfNeeded() async {
        guard settings.onboardingCompleted, !settings.notificationPermissionAsked else { return }
        settings.notificationPermissionAsked = true  // đặt trước khi await: gọi chồng (task chạy lại) không hỏi hai lần
        await notificationPermission.request()
    }
}
