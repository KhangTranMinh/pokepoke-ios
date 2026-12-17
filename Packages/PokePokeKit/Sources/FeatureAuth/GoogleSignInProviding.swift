import Foundation

/// Lấy Google ID token. App target cài đặt bằng GoogleSignIn SDK (contracts.md §10.2); test dùng fake.
public protocol GoogleSignInProviding: Sendable {
    @MainActor func idToken() async -> GoogleIdTokenResult
    /// URL callback của Google (mở lại app sau khi đăng nhập trên web). true = đã xử lý, không phải deeplink.
    @MainActor func handle(_ url: URL) -> Bool
}

public enum GoogleIdTokenResult: Equatable, Sendable {
    case token(String)
    case cancelled         // người dùng đóng màn Google: không báo lỗi
    case failed            // chưa cấu hình client ID, lỗi SDK, không có token
}
