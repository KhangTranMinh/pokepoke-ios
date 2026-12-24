import Foundation

/// Cấu hình phiên bản của server cho iOS (GET v1/app-config, api.md §12.1).
public struct AppUpdateInfo: Equatable, Sendable {
    public let minVersion: String  // "0.0.0" khi chưa cấu hình
    public let latestVersion: String?
    public let updateURL: URL?
    public init(minVersion: String, latestVersion: String?, updateURL: URL?) {
        self.minVersion = minVersion
        self.latestVersion = latestVersion
        self.updateURL = updateURL
    }
}
