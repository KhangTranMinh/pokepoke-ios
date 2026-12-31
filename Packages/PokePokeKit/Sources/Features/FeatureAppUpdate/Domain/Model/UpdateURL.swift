import Foundation

/// `updateUrl` của server (app-config và lỗi 426). Server luôn gửi `https://` (docs backend); khác → bỏ.
public enum UpdateURL {
    public static func parse(_ text: String?) -> URL? {
        guard let text, let url = URL(string: text), url.scheme?.lowercased() == "https" else { return nil }
        return url
    }
}
