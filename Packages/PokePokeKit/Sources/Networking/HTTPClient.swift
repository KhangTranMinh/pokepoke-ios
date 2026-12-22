import Core
import Foundation

public final class HTTPClient: Sendable {
    private let baseURL: URL
    private let transport: any HTTPTransport
    private let headers: @Sendable () -> [String: String]
    private let token: @Sendable () async -> String?
    private let onUnauthorized: @Sendable (_ token: String) async -> Void
    private let refresh: @Sendable (_ expiredAccessToken: String) async -> TokenRefreshResult

    /// - headers: header chung, đọc MỖI request (Accept-Language đổi theo ngôn ngữ app) — `ClientHeaders.make`.
    /// - token: session token hiện tại (nil = chưa đăng nhập).
    /// - onUnauthorized: gọi khi request CÓ token nhận 401 (trừ path "v1/heartbeat"); AppShell xóa session cục bộ.
    /// - refresh: gọi khi request CÓ token nhận `401 token_expired` (một lần); trả token mới để gửi lại.
    public init(baseURL: URL, transport: any HTTPTransport,
                headers: @escaping @Sendable () -> [String: String],
                token: @escaping @Sendable () async -> String?,
                onUnauthorized: @escaping @Sendable (_ token: String) async -> Void,
                refresh: @escaping @Sendable (_ expiredAccessToken: String) async -> TokenRefreshResult = { _ in .loggedOut }) {
        self.baseURL = baseURL
        self.transport = transport
        self.headers = headers
        self.token = token
        self.onUnauthorized = onUnauthorized
        self.refresh = refresh
    }

    /// Trả body khi 2xx. Lỗi đã dịch sẵn (plan.md §6): 404 → `.notFound`; HTTP khác → `.server(status, code)`;
    /// mạng / timeout → `.noConnection`; huỷ → `.cancelled`.
    @discardableResult
    public func send(_ request: HTTPRequest) async throws(AppError) -> Data {
        try await send(request, isRetry: false)
    }

    private func send(_ request: HTTPRequest, isRetry: Bool) async throws(AppError) -> Data {
        var components = URLComponents(url: baseURL.appendingPathComponent(request.path), resolvingAgainstBaseURL: false)
        if !request.query.isEmpty { components?.queryItems = request.query }
        guard let url = components?.url else { throw .unknown }
        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = request.method.rawValue
        urlRequest.timeoutInterval = 20
        for (name, value) in headers() { urlRequest.setValue(value, forHTTPHeaderField: name) }
        urlRequest.setValue("application/json", forHTTPHeaderField: "Accept")
        var sentToken: String?
        if request.sendsToken, let token = await token() {
            urlRequest.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            sentToken = token
        }
        if let body = request.body {
            urlRequest.httpBody = body
            urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        let (data, response) = try await appErrorOf { try await transport.send(urlRequest) }
        guard (200..<300).contains(response.statusCode) else {
            let code = Self.errorCode(in: data)
            if response.statusCode == 401, let sentToken {
                if code == "token_expired", !isRetry {
                    switch await refresh(sentToken) {
                    case .refreshed:
                        return try await send(request, isRetry: true)
                    case .failed(let error):
                        throw error
                    case .loggedOut:
                        break
                    }
                }
                if !request.path.hasSuffix("v1/heartbeat") { await onUnauthorized(sentToken) }
            }
            if response.statusCode == 404 { throw .notFound }
            throw .server(status: response.statusCode, code: code)
        }
        return data
    }

    /// Gửi rồi decode JSON bằng `JSONCoding.decoder`; JSON sai → `.invalidData`.
    public func send<T: Decodable>(_ request: HTTPRequest, as type: T.Type) async throws(AppError) -> T {
        let data = try await send(request)
        return try await appErrorOf { try JSONCoding.decoder.decode(T.self, from: data) }
    }

    private struct ErrorBody: Decodable {
        struct Inner: Decodable { let code: String? }
        let error: Inner?
    }

    static func errorCode(in data: Data) -> String? {
        (try? JSONCoding.decoder.decode(ErrorBody.self, from: data))?.error?.code
    }
}
