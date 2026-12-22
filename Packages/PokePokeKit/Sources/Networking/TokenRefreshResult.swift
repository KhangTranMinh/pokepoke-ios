import Core

/// Kết quả refresh, AppData trả cho HTTPClient.
public enum TokenRefreshResult: Sendable, Equatable {
    case refreshed(accessToken: String)   // đã có access token mới (do mình refresh, hoặc luồng khác vừa refresh xong)
    case loggedOut                        // refresh bị 401 / không có refresh token → coi như đăng xuất
    case failed(AppError)                 // mạng / 429 / 5xx / Keychain: giữ phiên, request báo lỗi này
}
