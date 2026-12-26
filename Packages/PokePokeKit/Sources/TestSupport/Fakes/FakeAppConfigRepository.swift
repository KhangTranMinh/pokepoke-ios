import AppUpdateDomain
import Foundation
import Types

// Fake repository cho test ViewModel / store. MainActor: test (@MainActor) đặt kết quả rồi gọi, không cần await.
// Method async của class MainActor thỏa được requirement async của protocol Sendable.

@MainActor
public final class FakeAppConfigRepository: AppConfigRepository {
    /// Mặc định như server chưa cấu hình: không chặn, không banner.
    public var result: Result<AppUpdateInfo, AppError>

    public nonisolated init(_ info: AppUpdateInfo = AppUpdateInfo(minVersion: "0.0.0", latestVersion: nil, updateURL: nil)) {
        result = .success(info)
    }

    public nonisolated init(error: AppError) { result = .failure(error) }

    public func updateInfo() async throws(AppError) -> AppUpdateInfo { try result.get() }
}
