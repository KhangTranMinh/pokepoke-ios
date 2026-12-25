import Types

public protocol AppConfigRepository: Sendable {
    /// GET v1/app-config?platform=ios (không gửi token).
    func updateInfo() async throws(AppError) -> AppUpdateInfo
}
