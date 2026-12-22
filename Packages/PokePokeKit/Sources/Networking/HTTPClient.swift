import Core
import Foundation

/// Lớp gửi request thật. Bản thật bọc URLSession; test dùng FakeTransport (TestSupport).
public protocol HTTPTransport: Sendable {
    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse)
}

public struct URLSessionTransport: HTTPTransport {
    private let session: URLSession
    public init(session: URLSession = .shared) { self.session = session }
    public func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        return (data, http)
    }
}

public enum HTTPMethod: String, Sendable { case get = "GET", post = "POST", put = "PUT", patch = "PATCH", delete = "DELETE" }

public struct HTTPRequest: Sendable, Equatable {
    public var method: HTTPMethod
    public var path: String                // không có "/" đầu, vd. "v1/pokemon"
    public var query: [URLQueryItem]
    public var body: Data?                 // JSON đã encode
    public var sendsToken: Bool            // false cho POST v1/auth/google
    public init(_ method: HTTPMethod, _ path: String, query: [URLQueryItem] = [], body: Data? = nil, sendsToken: Bool = true) {
        self.method = method
        self.path = path
        self.query = query
        self.body = body
        self.sendsToken = sendsToken
    }
}

/// Kết quả refresh, AppData trả cho HTTPClient.
public enum TokenRefreshResult: Sendable, Equatable {
    case refreshed(accessToken: String)   // đã có access token mới (do mình refresh, hoặc luồng khác vừa refresh xong)
    case loggedOut                        // refresh bị 401 / không có refresh token → coi như đăng xuất
    case failed(AppError)                 // mạng / 429 / 5xx / Keychain: giữ phiên, request báo lỗi này
}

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

public enum JSONCoding {
    /// Ngày ISO-8601 có hoặc không có phần thập phân giây.
    public static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let text = try container.decode(String.self)
            if let date = try? Date(text, strategy: .iso8601) { return date }
            if let date = try? Date(text, strategy: Date.ISO8601FormatStyle(includingFractionalSeconds: true)) { return date }
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Ngày không phải ISO-8601: \(text)")
        }
        return decoder
    }()

    public static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()
}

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
