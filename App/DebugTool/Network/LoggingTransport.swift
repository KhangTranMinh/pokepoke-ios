import Foundation
import Networking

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
            requestBody: request.httpBody.map { DebugText.pretty($0, maskingSecrets: true) }
        )
        do {
            let (data, response) = try await inner.send(request)
            entry.status = response.statusCode
            entry.responseBody = DebugText.pretty(data, maskingSecrets: true)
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
            result["Authorization"] =
                auth.hasPrefix("Bearer ")
                ? "Bearer " + DebugText.mask(String(auth.dropFirst(7))) : DebugText.mask(auth)
        }
        return result
    }

    private static func ms(since start: Date) -> Int { Int(Date().timeIntervalSince(start) * 1000) }
}
