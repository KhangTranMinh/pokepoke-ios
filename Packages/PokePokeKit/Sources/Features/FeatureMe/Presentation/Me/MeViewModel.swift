import AnalyticsDomain
import AppearanceDomain
import AuthDomain
import CreditDomain
import FlagDomain
import Foundation
import InAppMessageDomain
import Localization
import Navigation
import Observation
import PaymentDomain
import Types

@MainActor @Observable
public final class MeViewModel {
    public let appVersion: String
    public let languageName: String
    public var isConfirmingLogout = false
    public private(set) var isLoggingOut = false

    @ObservationIgnored private let sessionStore: SessionStore
    @ObservationIgnored private let router: Router
    @ObservationIgnored private let featureFlags: FeatureFlagsStore
    @ObservationIgnored private let credit: CreditStore
    private let payments: PaymentStore
    private let appearance: AppearanceStore
    @ObservationIgnored private let events: EventTracker
    private let messagePreference: MessagePreferenceStore
    @ObservationIgnored private let openSettings: @MainActor () -> Void

    public init(
        session: SessionStore, featureFlags: FeatureFlagsStore, credit: CreditStore, payments: PaymentStore,
        appearance: AppearanceStore, events: EventTracker,
        messagePreference: MessagePreferenceStore, router: Router,
        appVersion: String, openSettings: @escaping @MainActor () -> Void
    ) {
        sessionStore = session
        self.featureFlags = featureFlags
        self.credit = credit
        self.payments = payments
        self.appearance = appearance
        self.events = events
        self.messagePreference = messagePreference
        self.router = router
        self.appVersion = appVersion
        self.openSettings = openSettings
        languageName = L10n.string(L10n.language == "vi" ? "me_language_vi" : "me_language_en")
    }

    /// Công tắc "Chia sẻ dữ liệu sử dụng" (api.md §15.5).
    public var sharesUsageData: Bool {
        get { events.isSharingEnabled }
        set { events.setSharing(newValue) }
    }

    public var session: Session? { sessionStore.session }
    /// Hàng Credit: đã đăng nhập và cờ `credit_balance` hoặc `topup` bật.
    public var showsCredit: Bool {
        sessionStore.isLoggedIn && (featureFlags.isEnabled(.creditBalance) || featureFlags.isEnabled(.topup))
    }
    /// Số dư chỉ hiện khi cờ `credit_balance` bật.
    public var showsBalance: Bool { sessionStore.isLoggedIn && featureFlags.isEnabled(.creditBalance) }
    public var creditBalance: Int? { showsBalance ? credit.balance : nil }
    public var isCreditStale: Bool { showsBalance && credit.isStale }

    /// Mỗi lần mở màn Me (api.md §14.3). Số dư đang ẩn thì không gọi.
    public func refreshCredit() async {
        guard showsBalance else { return }
        await credit.refresh()
    }

    public func openCredit() { router.push(.credit) }

    /// Hàng "Gói thành viên": đã đăng nhập và cờ `subscription` bật.
    public var showsSubscription: Bool { sessionStore.isLoggedIn && featureFlags.isEnabled(.subscription) }
    /// Tên gói đang dùng nếu app đã biết.
    public var planName: String? {
        switch payments.planId {
        case SubscriptionPlan.monthly: L10n.string("payment_plan_monthly")
        case SubscriptionPlan.yearly: L10n.string("payment_plan_yearly")
        default: nil
        }
    }
    public func openSubscription() { router.push(.subscription) }

    /// Hàng "Lịch sử thanh toán": đã đăng nhập và cờ `topup` hoặc `subscription` bật.
    public var showsPayments: Bool {
        sessionStore.isLoggedIn && (featureFlags.isEnabled(.topup) || featureFlags.isEnabled(.subscription))
    }
    public func openTransactions() { router.push(.transactions) }

    /// Thanh toán mua gói đang chờ: nhắc ở hàng gói; còn lại là nạp credit, nhắc ở hàng Credit.
    public var hasPendingPlan: Bool {
        payments.pending.map { [SubscriptionPlan.monthly, SubscriptionPlan.yearly].contains($0.productId) } ?? false
    }
    public var hasPendingTopUp: Bool { payments.pending != nil && !hasPendingPlan }

    /// Hàng "Avatar & giao diện": đã đăng nhập và cờ `appearance` bật.
    public var showsAppearance: Bool { sessionStore.isLoggedIn && featureFlags.isEnabled(.appearance) }
    public var avatarImageURL: URL? { appearance.avatarImageURL }
    public var avatarFrameId: String? { appearance.frameId }
    public func openAppearance() { router.push(.appearance) }
    public func refreshAppearance() async { await appearance.refresh() }

    /// Công tắc "Tin khuyến khích" (api.md §21.3): đã đăng nhập và cờ `inapp_message` bật.
    public var showsPromotions: Bool { sessionStore.isLoggedIn && featureFlags.isEnabled(.inAppMessage) }
    /// nil = chưa biết.
    public var promotions: Bool? { messagePreference.promotions }
    public var isSavingPromotions: Bool { messagePreference.isSaving }
    public var error: AppError? {
        get { messagePreference.error }
        set { messagePreference.error = newValue }
    }
    public func setPromotions(_ enabled: Bool) async { await messagePreference.set(enabled) }
    public func refreshPromotions() async {
        guard showsPromotions else { return }
        await messagePreference.load()
    }

    /// `.task` của view: làm mới tên / email khi đã đăng nhập (lỗi bỏ qua).
    public func refreshAccount() async {
        guard sessionStore.isLoggedIn else { return }
        await sessionStore.refreshAccount()
    }

    public func login() { router.presentLogin() }
    public func openSessions() { router.push(.sessions) }
    public func openLanguageSettings() { openSettings() }

    public func logout() async {
        isLoggingOut = true
        await sessionStore.logout()
        isLoggingOut = false
        router.open(.init(tab: .me))
    }
}
