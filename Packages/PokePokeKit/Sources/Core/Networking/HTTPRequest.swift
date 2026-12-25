import Foundation

public enum HTTPMethod: String, Sendable { case get = "GET", post = "POST", put = "PUT", patch = "PATCH", delete = "DELETE" }

public struct HTTPRequest: Sendable, Equatable {
    public var method: HTTPMethod
    public var path: String  // không có "/" đầu, vd. "items/1"
    public var query: [URLQueryItem]
    public var body: Data?  // JSON đã encode
    public var sendsToken: Bool  // false: không gửi Authorization (vd. đăng nhập)
    public var reportsUnauthorized: Bool  // false: 401 của request này không gọi onUnauthorized (vẫn refresh)
    public init(
        _ method: HTTPMethod, _ path: String, query: [URLQueryItem] = [], body: Data? = nil, sendsToken: Bool = true,
        reportsUnauthorized: Bool = true
    ) {
        self.method = method
        self.path = path
        self.query = query
        self.body = body
        self.sendsToken = sendsToken
        self.reportsUnauthorized = reportsUnauthorized
    }
}

public struct HTTPRawResponse: Sendable, Equatable {
    public let status: Int
    public let body: Data
    public init(status: Int, body: Data) {
        self.status = status
        self.body = body
    }
}
