import Foundation

enum DebugText {
    static let limit = 64_000

    /// JSON → in đẹp; không phải JSON → UTF-8; không đọc được → "<binary N bytes>". Cắt ở `limit` ký tự.
    /// `maskingSecrets`: che giá trị `accessToken` / `refreshToken` / `idToken` (mọi độ sâu) — chỉ bản hiển thị.
    static func pretty(_ data: Data, maskingSecrets: Bool = false) -> String {
        var text: String
        if let parsed = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]),
            let formatted = try? JSONSerialization.data(
                withJSONObject: maskingSecrets ? maskSecrets(in: parsed) : parsed,
                options: [.prettyPrinted, .sortedKeys, .fragmentsAllowed]),
            let string = String(data: formatted, encoding: .utf8)
        {
            text = string
        } else if let string = String(data: data, encoding: .utf8) {
            text = string
        } else {
            return "<binary \(data.count) bytes>"
        }
        if text.count > limit { text = String(text.prefix(limit)) + "\n…(truncated)" }
        return text
    }

    static let secretKeys: Set<String> = ["accessToken", "refreshToken", "idToken"]

    private static func maskSecrets(in value: Any) -> Any {
        if let dictionary = value as? [String: Any] {
            return dictionary.reduce(into: [String: Any]()) { result, pair in
                if secretKeys.contains(pair.key), let text = pair.value as? String {
                    result[pair.key] = mask(text)
                } else {
                    result[pair.key] = maskSecrets(in: pair.value)
                }
            }
        }
        if let array = value as? [Any] { return array.map { maskSecrets(in: $0) } }
        return value
    }

    /// Che giá trị bí mật: ≤ 8 ký tự → toàn chấm; dài hơn → 4 ký tự đầu + 2 cuối + độ dài.
    static func mask(_ value: String) -> String {
        guard value.count > 8 else { return String(repeating: "•", count: value.count) }
        return "\(value.prefix(4))…\(value.suffix(2)) (\(value.count) chars)"
    }
}
