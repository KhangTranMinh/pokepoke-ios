import Types

public protocol AuthRepository: Sendable {
    /// Đọc Keychain đồng bộ (gọi lúc khởi động). nil = chưa đăng nhập.
    func storedSession() -> Session?
    /// Token cho HTTPClient.
    func token() async -> String?
    /// POST v1/auth/google → lưu Keychain. Token Google bị từ chối → `.server(401, "invalid_google_token")`.
    func login(googleIdToken: String) async throws(AppError) -> Session
    /// POST v1/auth/logout. Không đụng dữ liệu cục bộ.
    func logout() async throws(AppError)
    /// Xóa Keychain + token trong bộ nhớ. Lỗi Keychain chỉ ghi log.
    func clearLocal() async
    /// GET v1/me → Session mới (giữ loggedInAt), lưu Keychain.
    func refreshAccount() async throws(AppError) -> Session
    func sessions() async throws(AppError) -> [DeviceSession]
    func revokeSession(id: String) async throws(AppError)
}
