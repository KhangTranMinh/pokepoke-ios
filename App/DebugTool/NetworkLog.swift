import Foundation
import Networking
import Observation

struct NetworkLogEntry: Identifiable, Equatable, Sendable {
    let id: UUID
    let startedAt: Date
    let method: String
    let url: String
    let requestHeaders: [String: String]   // Authorization đã che
    let requestBody: String?
    var status: Int? = nil                  // nil = lỗi mạng
    var responseBody: String? = nil
    var errorDescription: String? = nil
    var durationMs: Int = 0
}

/// Log trong bộ nhớ, mới nhất đứng đầu, tối đa `capacity` dòng. Mất khi tắt app.
@MainActor @Observable
final class NetworkLog {
    static let capacity = 200
    private(set) var entries: [NetworkLogEntry] = []

    func add(_ entry: NetworkLogEntry) {
        entries.insert(entry, at: 0)
        if entries.count > Self.capacity { entries.removeLast(entries.count - Self.capacity) }
    }

    func clear() { entries.removeAll() }
}

/// Bọc transport thật: ghi request / response / lỗi rồi trả nguyên kết quả (lỗi vẫn ném lại).
struct LoggingTransport: HTTPTransport {
    let inner: any HTTPTransport
    let log: NetworkLog

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let start = Date()
        var entry = NetworkLogEntry(
            id: UUID(), startedAt: start,
            method: request.httpMethod ?? "GET",
            url: request.url?.absoluteString ?? "",
            requestHeaders: Self.maskedHeaders(request.allHTTPHeaderFields ?? [:]),
            requestBody: request.httpBody.map { DebugText.pretty($0) }
        )
        do {
            let (data, response) = try await inner.send(request)
            entry.status = response.statusCode
            entry.responseBody = DebugText.pretty(data)
            entry.durationMs = Self.ms(since: start)
            await log.add(entry)
            return (data, response)
        } catch {
            entry.errorDescription = String(describing: error)
            entry.durationMs = Self.ms(since: start)
            await log.add(entry)
            throw error
        }
    }

    static func maskedHeaders(_ headers: [String: String]) -> [String: String] {
        var result = headers
        if let auth = headers["Authorization"] {
            result["Authorization"] = auth.hasPrefix("Bearer ")
                ? "Bearer " + DebugText.mask(String(auth.dropFirst(7))) : DebugText.mask(auth)
        }
        return result
    }

    private static func ms(since start: Date) -> Int { Int(Date().timeIntervalSince(start) * 1000) }
}

enum DebugText {
    static let limit = 64_000

    /// JSON → in đẹp; không phải JSON → UTF-8; không đọc được → "<binary N bytes>". Cắt ở `limit` ký tự.
    static func pretty(_ data: Data) -> String {
        var text: String
        if let object = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]),
           let formatted = try? JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys, .fragmentsAllowed]),
           let string = String(data: formatted, encoding: .utf8) {
            text = string
        } else if let string = String(data: data, encoding: .utf8) {
            text = string
        } else {
            return "<binary \(data.count) bytes>"
        }
        if text.count > limit { text = String(text.prefix(limit)) + "\n…(truncated)" }
        return text
    }

    /// Che giá trị bí mật: ≤ 8 ký tự → toàn chấm; dài hơn → 4 ký tự đầu + 2 cuối + độ dài.
    static func mask(_ value: String) -> String {
        guard value.count > 8 else { return String(repeating: "•", count: value.count) }
        return "\(value.prefix(4))…\(value.suffix(2)) (\(value.count) chars)"
    }
}
