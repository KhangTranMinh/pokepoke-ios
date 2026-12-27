import Foundation
import Types

/// Tra chuỗi trong `Localizable.xcstrings` của target này.
/// Ngôn ngữ = ngôn ngữ app đang chạy: theo máy, hoặc người dùng chọn riêng cho app ở Settings của iOS
/// (đổi xong iOS khởi động lại app → không cần cập nhật trực tiếp). Không có đổi ngôn ngữ trong app.
public enum L10n {
    /// "en" | "vi".
    public static var language: String { normalized(Bundle.module.preferredLocalizations.first) }

    /// `L10n.string("home_search_not_found", query)` — tham số theo `%@`, `%ld`, `%.1f` trong chuỗi.
    public static func string(_ key: String, _ args: any CVarArg...) -> String {
        string(key, language: language, args)
    }

    /// Cho test / preview cần ngôn ngữ cố định.
    public static func string(_ key: String, language: String, _ args: [any CVarArg] = []) -> String {
        let bundle = Bundle.module.path(forResource: language, ofType: "lproj").flatMap(Bundle.init(path:)) ?? .module
        let format = bundle.localizedString(forKey: key, value: nil, table: nil)
        return args.isEmpty ? format : String(format: format, locale: Locale(identifier: language), arguments: args)
    }

    static func normalized(_ code: String?) -> String { code?.hasPrefix("vi") == true ? "vi" : "en" }
}

/// Text cho lỗi (giống app Android). Không bao giờ hiện `error.message` của server.
extension AppError {
    /// "error.code" của server có text riêng: `error_<code>_title` / `error_<code>_message`.
    static let knownServerCodes: Set<String> = [
        "rate_limited", "upstream_unavailable", "not_ready", "internal_error", "unauthorized",
        "favourite_limit_reached", "invalid_google_token", "account_conflict", "subscription_exists",
        "no_active_subscription", "payment_required", "pokemon_not_found",
    ]

    public var title: String { title(language: L10n.language) }
    public var message: String { message(language: L10n.language) }

    public func title(language: String) -> String {
        switch self {
        case .noConnection: L10n.string("ui_error_no_connection_title", language: language)
        case .notFound: L10n.string("ui_error_not_found_title", language: language)
        case .server(_, let code?) where Self.knownServerCodes.contains(code):
            L10n.string("error_\(code)_title", language: language)
        case .server: L10n.string("ui_error_server_title", language: language)
        case .invalidData, .storage, .cancelled, .unknown: L10n.string("ui_error_unknown_title", language: language)
        }
    }

    public func message(language: String) -> String {
        switch self {
        case .noConnection: L10n.string("ui_error_no_connection_message", language: language)
        case .notFound: L10n.string("ui_error_not_found_message", language: language)
        case .server(_, let code?) where Self.knownServerCodes.contains(code):
            L10n.string("error_\(code)_message", language: language)
        case .server(let status, _): L10n.string("ui_error_server_message", language: language, [status])
        case .invalidData, .storage, .cancelled, .unknown: L10n.string("ui_error_unknown_message", language: language)
        }
    }
}
