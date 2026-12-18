import AppState
import Core
import Domain
import Navigation
import Observation

@MainActor @Observable
public final class LoginViewModel {
    public private(set) var isSigningIn = false
    /// Lỗi backend (vd. token Google bị từ chối có text riêng `error_invalid_google_token_*`).
    public var error: AppError?
    /// Google SDK thất bại → alert `auth_google_failed`.
    public var googleFailed = false

    @ObservationIgnored private let session: SessionStore
    @ObservationIgnored private let google: any GoogleSignInProviding
    @ObservationIgnored private let router: Router

    public init(session: SessionStore, google: any GoogleSignInProviding, router: Router) {
        self.session = session
        self.google = google
        self.router = router
    }

    public func signInWithGoogle() async {
        guard !isSigningIn else { return }
        isSigningIn = true
        defer { isSigningIn = false }
        switch await google.idToken() {
        case .cancelled:
            return
        case .failed:
            googleFailed = true
        case .token(let token):
            do throws(AppError) {
                try await session.login(googleIdToken: token)
                router.loginSucceeded()          // đóng sheet, mở màn đang chờ (nếu có)
            } catch .cancelled {
            } catch {
                self.error = error
            }
        }
    }

    public func close() { router.loginDismissed() }
}
