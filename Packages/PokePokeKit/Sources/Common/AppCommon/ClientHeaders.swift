import Foundation

public enum ClientHeaders {
    /// Header chung mọi request (api.md đầu file, §12.2). `language`: "en" | "vi"; `appVersion`: CFBundleShortVersionString;
    /// `installationId`: cùng giá trị với heartbeat (§11).
    /// `sessionId`: phiên sử dụng (§15.2); nil (user tắt chia sẻ dữ liệu) → không có `X-Session-Id`.
    public static func make(
        language: String, deviceName: String, appVersion: String, installationId: String, sessionId: String? = nil
    ) -> [String: String] {
        var headers = [
            "Accept-Language": language, "X-Device-Name": deviceName,
            "X-App-Platform": "ios", "X-App-Version": appVersion,
            "X-Installation-Id": installationId,
        ]
        headers["X-Session-Id"] = sessionId
        return headers
    }

    /// Simulator: "<SIMULATOR_DEVICE_NAME> (Simulator)"; máy thật: `model` (vd. "iPhone").
    /// Chỉ ASCII in được (0x20–0x7E), cắt 64 ký tự, rỗng → "iPhone".
    public static func deviceName(environment: [String: String] = ProcessInfo.processInfo.environment, model: String) -> String {
        let raw = environment["SIMULATOR_DEVICE_NAME"].map { "\($0) (Simulator)" } ?? model
        let ascii = String(raw.unicodeScalars.filter { (0x20...0x7E).contains($0.value) }.map(Character.init))
        let trimmed = String(ascii.trimmingCharacters(in: .whitespaces).prefix(64)).trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty ? "iPhone" : trimmed
    }
}
