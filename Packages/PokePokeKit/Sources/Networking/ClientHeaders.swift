import Foundation

public enum ClientHeaders {
    /// Accept-Language + X-Device-Name (api.md đầu file). `language`: "en" | "vi".
    public static func make(language: String, deviceName: String) -> [String: String] {
        ["Accept-Language": language, "X-Device-Name": deviceName]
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
