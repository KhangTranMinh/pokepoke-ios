import Foundation

/// Thông tin gửi heartbeat (api.md §11.1), AppShell đọc mỗi lần gửi.
public struct HeartbeatDeviceInfo: Equatable, Sendable {
    public let flavor: String  // ENV_NAME
    public let appVersion: String
    public let buildNumber: Int
    public let osVersion: String  // UIDevice.current.systemVersion
    public let deviceModel: String  // = X-Device-Name
    public let locale: String  // "en" | "vi"
    public let pushEnabled: Bool
    public init(
        flavor: String, appVersion: String, buildNumber: Int, osVersion: String, deviceModel: String,
        locale: String, pushEnabled: Bool
    ) {
        self.flavor = flavor; self.appVersion = appVersion; self.buildNumber = buildNumber; self.osVersion = osVersion
        self.deviceModel = deviceModel; self.locale = locale; self.pushEnabled = pushEnabled
    }
}
