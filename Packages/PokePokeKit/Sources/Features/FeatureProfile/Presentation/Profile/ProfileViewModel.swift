import AnalyticsDomain
import AppearanceDomain
import AuthDomain
import CreditDomain
import FlagDomain
import Foundation
import InAppDomain
import Localization
import Navigation
import Observation
import ShopDomain
import Types

@MainActor @Observable
public final class ProfileViewModel {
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
        languageName = L10n.string(L10n.language == "vi" ? "profile_language_vi" : "profile_language_en")
    }

    /// Công tắc "Chia sẻ dữ liệu sử dụng" (api.md §15.5).
    public var sharesUsageData: Bool {
        get { events.isSharingEnabled }
        set { events.setSharing(newValue) }
    }

    public var session: Session? { sessionStore.session }
    /// Hàng Credit: đã đăng nhập và cờ `credit_balance` bật.
    public var showsCredit: Bool { sessionStore.isLoggedIn && featureFlags.isEnabled(.creditBalance) }
    public var creditBalance: Int? { credit.balance }
    public var isCreditStale: Bool { credit.isStale }

    /// Mỗi lần mở màn Me (api.md §14.3). Hàng đang ẩn thì không gọi.
    public func refreshCredit() async {
        guard showsCredit else { return }
        await credit.refresh()
    }

    public func openCredit() { router.push(.creditHistory) }

    /// Hàng cửa hàng và Lịch sử giao dịch: đã đăng nhập và cờ `topup` hoặc `subscription` bật.
    public var shopEntry: ShopEntry? {
        guard sessionStore.isLoggedIn else { return nil }
        return switch (featureFlags.isEnabled(.topup), featureFlags.isEnabled(.subscription)) {
        case (true, true): .all
        case (true, false): .credits
        case (false, true): .subscription
        case (false, false): nil
        }
    }
    public var showsShop: Bool { shopEntry != nil }
    public var hasPendingPayment: Bool { payments.pending != nil }
    /// Chỉ có gói thì vào thẳng màn gói; có nạp credit thì vào cửa hàng (có hàng dẫn sang gói).
    public func openShop() { router.push(shopEntry == .subscription ? .subscription : .shop) }
    public func openTransactions() { router.push(.transactions) }

    /// Hàng "Avatar & giao diện": đã đăng nhập và cờ `appearance` bật.
    public var showsAppearance: Bool { sessionStore.isLoggedIn && featureFlags.isEnabled(.appearance) }
    public var avatarImageURL: URL? { appearance.avatarImageURL }
    public var avatarFrameId: String? { appearance.frameId }
    public func openAppearance() { router.push(.appearance) }
    public func refreshAppearance() async { await appearance.refresh() }

    /// Công tắc "Tin khuyến khích" (api.md §21.3): đã đăng nhập và cờ `inapp` bật.
    public var showsPromotions: Bool { sessionStore.isLoggedIn && featureFlags.isEnabled(.inapp) }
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
