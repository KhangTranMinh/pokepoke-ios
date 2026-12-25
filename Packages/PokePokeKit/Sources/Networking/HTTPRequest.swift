import Foundation

public enum HTTPMethod: String, Sendable { case get = "GET", post = "POST", put = "PUT", patch = "PATCH", delete = "DELETE" }

public struct HTTPRequest: Sendable, Equatable {
    public var method: HTTPMethod
    public var path: String  // không có "/" đầu, vd. "v1/pokemon"
    public var query: [URLQueryItem]
    public var body: Data?  // JSON đã encode
    public var sendsToken: Bool  // false cho POST v1/auth/google
    public init(_ method: HTTPMethod, _ path: String, query: [URLQueryItem] = [], body: Data? = nil, sendsToken: Bool = true) {
        self.method = method
        self.path = path
        self.query = query
        self.body = body
        self.sendsToken = sendsToken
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
