import Core
import Foundation

public final class HTTPClient: Sendable {
    private let baseURL: URL
    private let transport: any HTTPTransport
    private let headers: @Sendable () -> [String: String]
    private let token: @Sendable () async -> String?
    private let onUnauthorized: @Sendable (_ token: String) async -> Void
    private let refresh: @Sendable (_ expiredAccessToken: String) async -> TokenRefreshResult
    private let onUpdateRequired: @Sendable (_ updateURL: URL?) async -> Void
    private let onFeatureDisabled: @Sendable (_ key: String?) async -> Void

    /// - headers: header chung, đọc MỖI request (Accept-Language đổi theo ngôn ngữ app) — `ClientHeaders.make`.
    /// - token: session token hiện tại (nil = chưa đăng nhập).
    /// - onUnauthorized: gọi khi request CÓ token nhận 401 (trừ path "v1/heartbeat"); AppShell xóa session cục bộ.
    /// - refresh: gọi khi request CÓ token nhận `401 token_expired` (một lần); trả token mới để gửi lại.
    /// - onUpdateRequired: gọi khi request bất kỳ nhận `426 update_required` (api.md §12.2); không retry, không đăng xuất.
    /// - onFeatureDisabled: gọi khi request bất kỳ nhận `403 feature_disabled` (api.md §13.3); `key` = `error.feature`.
    public init(
        baseURL: URL, transport: any HTTPTransport,
        headers: @escaping @Sendable () -> [String: String],
        token: @escaping @Sendable () async -> String?,
        onUnauthorized: @escaping @Sendable (_ token: String) async -> Void,
        refresh: @escaping @Sendable (_ expiredAccessToken: String) async -> TokenRefreshResult = { _ in .loggedOut },
        onUpdateRequired: @escaping @Sendable (_ updateURL: URL?) async -> Void = { _ in },
        onFeatureDisabled: @escaping @Sendable (_ key: String?) async -> Void = { _ in }
    ) {
        self.baseURL = baseURL
        self.transport = transport
        self.headers = headers
        self.token = token
        self.onUnauthorized = onUnauthorized
        self.refresh = refresh
        self.onUpdateRequired = onUpdateRequired
        self.onFeatureDisabled = onFeatureDisabled
    }

    /// Trả body khi 2xx. Lỗi đã dịch sẵn (plan.md §6): 404 → `.notFound`; HTTP khác → `.server(status, code)`;
    /// mạng / timeout → `.noConnection`; huỷ → `.cancelled`.
    @discardableResult
    public func send(_ request: HTTPRequest) async throws(AppError) -> Data {
        let response = try await perform(request, isRetry: false)
        guard (200..<300).contains(response.status) else {
            if response.status == 404 { throw .notFound }
            throw .server(status: response.status, code: Self.errorBody(in: response.body)?.code)
        }
        return response.body
    }

    /// Như `send` (Bearer, refresh, `401` / `403` / `426` như nhau) nhưng mã HTTP lỗi trả về kèm body, không throw.
    /// Chỉ throw khi không có response (mạng, huỷ) hoặc khi refresh token lỗi. Dùng cho trang nhúng (RewardsHost).
    public func sendRaw(_ request: HTTPRequest) async throws(AppError) -> HTTPRawResponse {
        try await perform(request, isRetry: false)
    }

    private func perform(_ request: HTTPRequest, isRetry: Bool) async throws(AppError) -> HTTPRawResponse {
        var components = URLComponents(url: baseURL.appendingPathComponent(request.path), resolvingAgainstBaseURL: false)
        if !request.query.isEmpty {
            components?.queryItems = request.query
            // URLComponents để nguyên "+" mà server đọc thành dấu cách (vd. cursor mờ phải gửi lại nguyên văn).
            let query = components?.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
            components?.percentEncodedQuery = query
        }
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
            let error = Self.errorBody(in: data)
            let code = error?.code
            if response.statusCode == 426, code == "update_required" {
                await onUpdateRequired(UpdateURL.parse(error?.updateUrl))
            }
            if response.statusCode == 403, code == "feature_disabled" {
                await onFeatureDisabled(error?.feature)
            }
            if response.statusCode == 401, let sentToken {
                if code == "token_expired", !isRetry {
                    switch await refresh(sentToken) {
                    case .refreshed:
                        return try await perform(request, isRetry: true)
                    case .failed(let error):
                        throw error
                    case .loggedOut:
                        break
                    }
                }
                if !request.path.hasSuffix("v1/heartbeat") { await onUnauthorized(sentToken) }
            }
            return HTTPRawResponse(status: response.statusCode, body: data)
        }
        return HTTPRawResponse(status: response.statusCode, body: data)
    }

    /// Gửi rồi decode JSON bằng `JSONCoding.decoder`; JSON sai → `.invalidData`.
    public func send<T: Decodable>(_ request: HTTPRequest, as type: T.Type) async throws(AppError) -> T {
        let data = try await send(request)
        return try await appErrorOf { try JSONCoding.decoder.decode(T.self, from: data) }
    }

    private struct ErrorBody: Decodable {
        struct Inner: Decodable {
            let code: String?
            let updateUrl: String?
            let feature: String?
        }
        let error: Inner?
    }

    private static func errorBody(in data: Data) -> ErrorBody.Inner? {
        (try? JSONCoding.decoder.decode(ErrorBody.self, from: data))?.error
    }
}
