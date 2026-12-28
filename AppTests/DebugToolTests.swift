import Foundation
import Navigation
import Networking
import Storage
import Synchronization
import Testing
import UIKit

@testable import PokePoke

/// Store giả trong bộ nhớ (TestSupport của package không phải product nên không import được).
private final class MemoryStore: KeyValueStore {
    private let storage = Mutex<[String: String]>([:])
    func string(_ key: String) -> String? { storage.withLock { $0[key] } }
    func set(_ value: String?, _ key: String) { storage.withLock { $0[key] = value } }
}

/// Transport giả trong test của App target (TestSupport của package không phải product nên không import được).
private struct StubTransport: HTTPTransport {
    let result: Result<(Data, Int), URLError>
    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        switch result {
        case .success(let (data, status)):
            let response =
                HTTPURLResponse(
                    url: request.url ?? URL(fileURLWithPath: "/"), statusCode: status,
                    httpVersion: nil, headerFields: nil) ?? HTTPURLResponse()
            return (data, response)
        case .failure(let error):
            throw error
        }
    }
}

@MainActor
struct LoggingTransportTests {
    private func request() throws -> URLRequest {
        var request = URLRequest(url: try #require(URL(string: "https://dev.pokepoke-khang.duckdns.org/v1/pokemon?offset=0")))
        request.httpMethod = "GET"
        request.setValue("Bearer abcdefghijklmnop", forHTTPHeaderField: "Authorization")
        request.setValue("en", forHTTPHeaderField: "Accept-Language")
        return request
    }

    @Test("success is logged with status, pretty body and masked token")
    func success() async throws {
        let log = NetworkLog()
        let transport = LoggingTransport(inner: StubTransport(result: .success((Data(#"{"b":1,"a":2}"#.utf8), 200))), log: log)
        let (data, response) = try await transport.send(try request())
        #expect(response.statusCode == 200)
        #expect(String(decoding: data, as: UTF8.self) == #"{"b":1,"a":2}"#)  // dữ liệu trả về không đổi
        let entry = try #require(log.entries.first)
        #expect(entry.status == 200)
        #expect(entry.method == "GET")
        #expect(entry.responseBody?.contains("\"a\" : 2") == true)
        #expect(entry.requestHeaders["Authorization"] == "Bearer abcd…op (16 chars)")
        #expect(entry.requestHeaders["Accept-Language"] == "en")
    }

    @Test("token fields are masked at any depth in request and response bodies, other data untouched")
    func masksSecrets() async throws {
        let log = NetworkLog()
        let response =
            #"{"session":{"accessToken":"access-token-value","refreshToken":"refresh-token-value","n":1},"list":[{"idToken":"google-id-token"}],"name":"Ash"}"#
        let transport = LoggingTransport(inner: StubTransport(result: .success((Data(response.utf8), 200))), log: log)
        var request = try request()
        request.httpMethod = "POST"
        request.httpBody = Data(#"{"refreshToken":"refresh-token-value"}"#.utf8)
        let (data, _) = try await transport.send(request)
        #expect(String(decoding: data, as: UTF8.self) == response)  // dữ liệu thật không đổi
        let entry = try #require(log.entries.first)
        let body = try #require(entry.responseBody)
        #expect(!body.contains("access-token-value") && !body.contains("refresh-token-value") && !body.contains("google-id-token"))
        #expect(body.contains(DebugText.mask("access-token-value")))
        #expect(body.contains(DebugText.mask("google-id-token")))
        #expect(body.contains("\"name\" : \"Ash\""))
        let sent = try #require(entry.requestBody)
        #expect(!sent.contains("refresh-token-value") && sent.contains(DebugText.mask("refresh-token-value")))
        #expect(request.httpBody == Data(#"{"refreshToken":"refresh-token-value"}"#.utf8))
    }

    @Test("a body that is not JSON is kept as is")
    func nonJSONBodyUnchanged() async throws {
        let log = NetworkLog()
        let transport = LoggingTransport(inner: StubTransport(result: .success((Data("plain accessToken text".utf8), 200))), log: log)
        _ = try await transport.send(try request())
        #expect(log.entries.first?.responseBody == "plain accessToken text")
    }

    @Test("network error is logged and rethrown")
    func failure() async throws {
        let log = NetworkLog()
        let transport = LoggingTransport(inner: StubTransport(result: .failure(URLError(.notConnectedToInternet))), log: log)
        await #expect(throws: URLError.self) { try await transport.send(try self.request()) }
        let entry = try #require(log.entries.first)
        #expect(entry.status == nil)
        #expect(entry.errorDescription != nil)
    }

    @Test("log keeps newest first and at most capacity entries")
    func capacity() {
        let log = NetworkLog()
        for i in 0..<(NetworkLog.capacity + 5) {
            log.add(NetworkLogEntry(id: UUID(), startedAt: Date(), method: "GET", url: "\(i)", requestHeaders: [:], requestBody: nil))
        }
        #expect(log.entries.count == NetworkLog.capacity)
        #expect(log.entries.first?.url == "\(NetworkLog.capacity + 4)")
        log.clear()
        #expect(log.entries.isEmpty)
    }
}

struct DebugTextTests {
    @Test("pretty prints JSON, keeps plain text, marks binary")
    func pretty() {
        #expect(DebugText.pretty(Data(#"{"a":1}"#.utf8)) == "{\n  \"a\" : 1\n}")
        #expect(DebugText.pretty(Data("hello".utf8)) == "hello")
        #expect(DebugText.pretty(Data([0xFF, 0xFE, 0xFD])) == "<binary 3 bytes>")
        #expect(DebugText.pretty(Data(String(repeating: "x", count: DebugText.limit + 10).utf8)).hasSuffix("…(truncated)"))
    }

    @Test("mask hides short values fully and long values partly")
    func mask() {
        #expect(DebugText.mask("12345678") == "••••••••")
        #expect(DebugText.mask("abcdefghij") == "abcd…ij (10 chars)")
        #expect(DebugText.mask("") == "")
    }
}

struct BugPlacementTests {
    private let bounds = CGRect(x: 0, y: 0, width: 400, height: 800)
    private let insets = UIEdgeInsets(top: 50, left: 0, bottom: 30, right: 0)

    @Test("drop snaps to the nearest side and keeps vertical position as a fraction")
    func snap() {
        let left = BugPlacement.snapped(CGPoint(x: 100, y: 424), in: bounds, insets: insets)
        #expect(left.side == .left)
        let right = BugPlacement.snapped(CGPoint(x: 300, y: 2000), in: bounds, insets: insets)
        #expect(right == BugPlacement(side: .right, fraction: 1))
        let center = left.center(in: bounds, insets: insets)
        #expect(center.x == 32)  // margin 8 + nửa nút 24
        #expect(abs(center.y - 424) < 0.001)
    }

    @Test("on the right edge the bug stays above the chatbot button; the left edge is free")
    func chatbotButtonCorner() {
        let bottom = bounds.height - insets.bottom
        let right = BugPlacement(side: .right, fraction: 1).center(in: bounds, insets: insets)
        #expect(right.y + BugPlacement.size / 2 <= bottom - BugPlacement.chatbotReserve)
        let left = BugPlacement(side: .left, fraction: 1).center(in: bounds, insets: insets)
        #expect(left.y + BugPlacement.size / 2 == bottom - BugPlacement.margin)
    }

    @Test("placement survives save and load, garbage falls back to default")
    func persistence() {
        let store = MemoryStore()
        #expect(BugPlacement.load(store) == .standard)
        BugPlacement(side: .left, fraction: 0.25).save(store)
        #expect(BugPlacement.load(store) == BugPlacement(side: .left, fraction: 0.25))
        store.set("middle", BugPlacement.sideKey)
        #expect(BugPlacement.load(store) == .standard)
    }
}

struct StorageInspectorTests {
    @Test("user defaults sorted by key, non-string values described")
    func defaults() {
        let items = StorageInspector.userDefaults(["b": "2", "a": 1])
        #expect(items == [StorageItem(key: "a", value: "1"), StorageItem(key: "b", value: "2")])
        #expect(StorageInspector.userDefaults(nil).isEmpty)
    }

    @Test("files listed recursively with root folder name and size")
    func files() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root.appendingPathComponent("sub"), withIntermediateDirectories: true)
        try Data("{}".utf8).write(to: root.appendingPathComponent("a.json"))
        try Data("12345".utf8).write(to: root.appendingPathComponent("sub/b.txt"))
        defer { try? FileManager.default.removeItem(at: root) }
        let files = StorageInspector.files(in: [root])
        #expect(files.map(\.path) == ["\(root.lastPathComponent)/a.json", "\(root.lastPathComponent)/sub/b.txt"])
        #expect(files.map(\.size) == [2, 5])
    }
}

@MainActor
struct DebugNotificationTests {
    @Test("payload opens details through the same parser as real push")
    func payload() {
        let fields = DebugNotifications.content(pokemonId: "25").userInfo as? [String: String] ?? [:]
        #expect(RandomPokemonPush.pokemonId(from: fields) == 25)
        let invalid = DebugNotifications.content(pokemonId: "25", type: "other").userInfo as? [String: String] ?? [:]
        #expect(RandomPokemonPush.pokemonId(from: invalid) == nil)
    }
}
