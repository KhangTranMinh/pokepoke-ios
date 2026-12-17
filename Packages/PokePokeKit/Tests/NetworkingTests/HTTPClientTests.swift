import Core
import Foundation
import Testing
import TestSupport
@testable import Networking

actor TokenLog { var tokens: [String] = []; func add(_ t: String) { tokens.append(t) } }

func makeClient(_ transport: FakeTransport, token: String? = "abc", log: TokenLog = TokenLog()) throws -> HTTPClient {
    HTTPClient(baseURL: try #require(URL(string: "https://example.com/")), transport: transport,
               headers: { ClientHeaders.make(language: "vi", deviceName: "iPhone 17 (Simulator)") },
               token: { token }, onUnauthorized: { await log.add($0) })
}

@Test("401 with a token calls onUnauthorized and throws server error")
func unauthorized() async throws {
    let transport = FakeTransport()
    transport.on("GET v1/me", .json(status: 401, body: #"{"error":{"code":"unauthorized","message":"x"}}"#))
    let log = TokenLog()
    let client = try makeClient(transport, log: log)
    await #expect(throws: AppError.server(status: 401, code: "unauthorized")) { try await client.send(HTTPRequest(.get, "v1/me")) }
    #expect(await log.tokens == ["abc"])
    let sent = try #require(transport.requests.first)
    #expect(sent.value(forHTTPHeaderField: "Authorization") == "Bearer abc")
    #expect(sent.value(forHTTPHeaderField: "Accept-Language") == "vi")
}

@Test("404, offline and bad JSON map to AppError")
func errors() async throws {
    let transport = FakeTransport()
    transport.on("GET v1/pokemon/9999", .json(status: 404, body: "{}"))
    transport.on("GET v1/offline", .failure(.notConnectedToInternet))
    transport.on("GET v1/bad", .json(status: 200, body: "not json"))
    let client = try makeClient(transport, token: nil)
    await #expect(throws: AppError.notFound) { try await client.send(HTTPRequest(.get, "v1/pokemon/9999")) }
    await #expect(throws: AppError.noConnection) { try await client.send(HTTPRequest(.get, "v1/offline")) }
    await #expect(throws: AppError.invalidData) { try await client.send(HTTPRequest(.get, "v1/bad"), as: [Int].self) }
}

@Test("device name keeps printable ASCII only")
func deviceName() {
    #expect(ClientHeaders.deviceName(environment: ["SIMULATOR_DEVICE_NAME": "iPhone 17"], model: "iPhone") == "iPhone 17 (Simulator)")
    #expect(ClientHeaders.deviceName(environment: [:], model: "  ") == "iPhone")
}

@Test("request sends Accept and X-Device-Name, Content-Type only when there is a body")
func requestHeaders() async throws {
    let transport = FakeTransport()
    transport.on("GET v1/pokemon", .json(status: 200, body: "[]"))
    transport.on("POST v1/favourites", .json(status: 200, body: "{}"))
    let client = try makeClient(transport)
    try await client.send(HTTPRequest(.get, "v1/pokemon"))
    try await client.send(HTTPRequest(.post, "v1/favourites", body: Data(#"{"id":1}"#.utf8)))
    let get = try #require(transport.requests.first)
    let post = try #require(transport.requests.last)
    #expect(get.value(forHTTPHeaderField: "Accept") == "application/json")
    #expect(get.value(forHTTPHeaderField: "X-Device-Name") == "iPhone 17 (Simulator)")
    #expect(get.value(forHTTPHeaderField: "Content-Type") == nil)
    #expect(get.httpBody == nil)
    #expect(post.value(forHTTPHeaderField: "Content-Type") == "application/json")
    #expect(post.httpBody == Data(#"{"id":1}"#.utf8))
    #expect(post.httpMethod == "POST")
}

@Test("query items end up in the request URL")
func queryItems() async throws {
    let transport = FakeTransport()
    transport.on("GET v1/pokemon", .json(status: 200, body: "[]"))
    let client = try makeClient(transport)
    try await client.send(HTTPRequest(.get, "v1/pokemon", query: [URLQueryItem(name: "limit", value: "20"), URLQueryItem(name: "offset", value: "40")]))
    let url = try #require(transport.requests.first?.url)
    #expect(url.absoluteString == "https://example.com/v1/pokemon?limit=20&offset=40")
}

@Test("no token means no Authorization header and a 401 does not call onUnauthorized")
func noTokenNoAuthorization() async throws {
    let transport = FakeTransport()
    transport.on("GET v1/me", .json(status: 401, body: #"{"error":{"code":"unauthorized"}}"#))
    let log = TokenLog()
    let client = try makeClient(transport, token: nil, log: log)
    await #expect(throws: AppError.server(status: 401, code: "unauthorized")) { try await client.send(HTTPRequest(.get, "v1/me")) }
    #expect(try #require(transport.requests.first).value(forHTTPHeaderField: "Authorization") == nil)
    #expect(await log.tokens.isEmpty)
}

@Test("sendsToken false skips Authorization even when a token exists")
func sendsTokenFalse() async throws {
    let transport = FakeTransport()
    transport.on("POST v1/auth/google", .json(status: 200, body: "{}"))
    let log = TokenLog()
    let client = try makeClient(transport, log: log)
    try await client.send(HTTPRequest(.post, "v1/auth/google", body: Data("{}".utf8), sendsToken: false))
    #expect(try #require(transport.requests.first).value(forHTTPHeaderField: "Authorization") == nil)
}

@Test("401 on v1/heartbeat does not call onUnauthorized")
func heartbeatUnauthorized() async throws {
    let transport = FakeTransport()
    transport.on("POST v1/heartbeat", .json(status: 401, body: #"{"error":{"code":"unauthorized"}}"#))
    let log = TokenLog()
    let client = try makeClient(transport, log: log)
    await #expect(throws: AppError.server(status: 401, code: "unauthorized")) {
        try await client.send(HTTPRequest(.post, "v1/heartbeat", body: Data("{}".utf8)))
    }
    #expect(await log.tokens.isEmpty)
}

@Test("429 with a JSON error body maps to server error with the code")
func rateLimited() async throws {
    let transport = FakeTransport()
    transport.on("GET v1/pokemon", .json(status: 429, body: #"{"error":{"code":"rate_limited","message":"slow down"}}"#))
    let client = try makeClient(transport)
    await #expect(throws: AppError.server(status: 429, code: "rate_limited")) { try await client.send(HTTPRequest(.get, "v1/pokemon")) }
}

@Test("error body that is not JSON gives a nil code")
func nonJSONErrorBody() async throws {
    let transport = FakeTransport()
    transport.on("GET v1/pokemon", .json(status: 502, body: "<html>Bad Gateway</html>"))
    let client = try makeClient(transport)
    await #expect(throws: AppError.server(status: 502, code: nil)) { try await client.send(HTTPRequest(.get, "v1/pokemon")) }
}

private struct Stamp: Decodable { let at: Date }

@Test("ISO dates decode with and without fractional seconds")
func isoDates() throws {
    let plain = try JSONCoding.decoder.decode(Stamp.self, from: Data(#"{"at":"2026-12-17T10:30:00Z"}"#.utf8))
    let fractional = try JSONCoding.decoder.decode(Stamp.self, from: Data(#"{"at":"2026-12-17T10:30:00.123Z"}"#.utf8))
    #expect(plain.at.timeIntervalSince1970 == 1_797_503_400)
    #expect(abs(fractional.at.timeIntervalSince(plain.at) - 0.123) < 0.001)
    #expect(throws: DecodingError.self) { try JSONCoding.decoder.decode(Stamp.self, from: Data(#"{"at":"yesterday"}"#.utf8)) }
}

@Test("device name is cut to 64 characters")
func deviceNameTruncated() {
    let long = String(repeating: "A", count: 100)
    let name = ClientHeaders.deviceName(environment: [:], model: long)
    #expect(name.count == 64)
    #expect(name == String(repeating: "A", count: 64))
}
