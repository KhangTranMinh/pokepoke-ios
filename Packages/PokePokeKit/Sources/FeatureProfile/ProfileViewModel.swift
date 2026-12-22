import AppState
import Domain
import Localization
import Navigation
import Observation

@MainActor @Observable
public final class ProfileViewModel {
    public let appVersion: String
    public let languageName: String
    public var isConfirmingLogout = false
    public private(set) var isLoggingOut = false

    @ObservationIgnored private let sessionStore: SessionStore
    @ObservationIgnored private let router: Router
    @ObservationIgnored private let openSettings: @MainActor () -> Void

    public init(session: SessionStore, router: Router, appVersion: String, openSettings: @escaping @MainActor () -> Void) {
        sessionStore = session
        self.router = router
        self.appVersion = appVersion
        self.openSettings = openSettings
        languageName = L10n.string(L10n.language == "vi" ? "profile_language_vi" : "profile_language_en")
    }

    public var session: Session? { sessionStore.session }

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
