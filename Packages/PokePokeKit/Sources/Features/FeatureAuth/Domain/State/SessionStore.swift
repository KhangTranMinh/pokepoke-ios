import FavouriteDomain
import Foundation
import Observation
import Types

/// Phiên đăng nhập hiện tại, dùng chung toàn app. Đăng nhập xong → đồng bộ favourite; đăng xuất / 401 → xóa favourite.
@MainActor @Observable
public final class SessionStore {
    public private(set) var session: Session?
    public var isLoggedIn: Bool { session != nil }

    /// Gọi ngay sau khi đăng nhập / đăng xuất / 401 (trước khi Router mở đích đang chờ).
    @ObservationIgnored public var onUserChange: @MainActor () -> Void = {}

    @ObservationIgnored private let auth: any AuthRepository
    @ObservationIgnored private let favourites: FavouritesStore

    public init(auth: any AuthRepository, favourites: FavouritesStore) {
        self.auth = auth
        self.favourites = favourites
        session = auth.storedSession()
    }

    /// Khởi động app khi đã đăng nhập: nạp cache favourite, đồng bộ nền, làm mới tên / email.
    public func start() async {
        guard isLoggedIn else { return }
        await favourites.loadCache()
        async let sync: Void = favourites.sync()
        async let account: Void = refreshAccount()
        _ = await (sync, account)
    }

    public func login(googleIdToken: String) async throws(AppError) {
        session = try await auth.login(googleIdToken: googleIdToken)
        onUserChange()
        Task { await favourites.sync() }  // không chờ: màn login đóng ngay
    }

    /// Báo server (lỗi bỏ qua: token vẫn bị bỏ ở máy) rồi xóa cục bộ.
    public func logout() async {
        try? await auth.logout()
        await signOutLocally()
    }

    /// HTTPClient nhận 401 cho `token`: chỉ xử lý nếu đó vẫn là token hiện tại (nhiều 401 cùng lúc → một lần).
    public func handleUnauthorized(token: String) async {
        guard isLoggedIn, await auth.token() == token else { return }
        await signOutLocally()
    }

    public func refreshAccount() async {
        guard let current = session, let fresh = try? await auth.refreshAccount(), fresh.userId == current.userId else { return }
        session = fresh
    }

    public func sessions() async throws(AppError) -> [DeviceSession] { try await auth.sessions() }
    public func revokeSession(id: String) async throws(AppError) { try await auth.revokeSession(id: id) }

    private func signOutLocally() async {
        await auth.clearLocal()
        session = nil
        onUserChange()
        await favourites.clear()
    }
}
