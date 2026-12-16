import Foundation

/// Giá trị theo môi trường, đọc từ Info.plist (giá trị gốc ở configs/*.xcconfig).
public struct AppConfig: Sendable, Equatable {
    public let envName: String            // "dev" | "qa" | "prod"
    public let baseURL: URL               // có "/" cuối
    public let deeplinkScheme: String
    public let googleIOSClientID: String?     // nil khi chưa cấu hình (trước I10)
    public let googleServerClientID: String
    public let appVersion: String         // CFBundleShortVersionString
    public let buildNumber: Int           // CFBundleVersion

    public init(envName: String, baseURL: URL, deeplinkScheme: String, googleIOSClientID: String?,
                googleServerClientID: String, appVersion: String, buildNumber: Int) {
        self.envName = envName
        self.baseURL = baseURL
        self.deeplinkScheme = deeplinkScheme
        self.googleIOSClientID = googleIOSClientID
        self.googleServerClientID = googleServerClientID
        self.appVersion = appVersion
        self.buildNumber = buildNumber
    }

    /// Thiếu key bắt buộc = lỗi cấu hình build → dừng app ngay (preconditionFailure), không đoán giá trị.
    public static func fromInfoPlist(_ bundle: Bundle = .main) -> AppConfig {
        func optional(_ key: String) -> String? {
            guard let value = bundle.object(forInfoDictionaryKey: key) as? String, !value.isEmpty else { return nil }
            return value
        }
        func required(_ key: String) -> String {
            guard let value = optional(key) else { preconditionFailure("Info.plist thiếu \(key)") }
            return value
        }
        guard let url = URL(string: required("BASE_URL")) else { preconditionFailure("BASE_URL sai") }
        return AppConfig(
            envName: required("ENV_NAME"),
            baseURL: url,
            deeplinkScheme: required("DEEPLINK_SCHEME"),
            googleIOSClientID: optional("GOOGLE_IOS_CLIENT_ID"),
            googleServerClientID: required("GOOGLE_SERVER_CLIENT_ID"),
            appVersion: required("CFBundleShortVersionString"),
            buildNumber: Int(required("CFBundleVersion")) ?? 0
        )
    }
}
