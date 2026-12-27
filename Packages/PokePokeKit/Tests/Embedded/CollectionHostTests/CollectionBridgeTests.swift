import Foundation
import Networking
import PokePokeCollection
import Synchronization
import TestSupport
import Testing

@testable import CollectionHost

struct CollectionBridgeTests {
    let transport = FakeTransport()
    let unauthorized = CallRecorder<String>()

    private func makeBridge(
        transport custom: (any HTTPTransport)? = nil, refresh: TokenRefreshResult = .loggedOut
    ) throws -> CollectionBridge {
        CollectionBridge(
            client: HTTPClient(
                baseURL: try #require(URL(string: "https://example.test/")), transport: custom ?? transport,
                headers: { ["X-Installation-Id": "install-1"] }, token: { "secret-token" },
                onUnauthorized: { [unauthorized] in unauthorized.record($0) },
                refresh: { _ in refresh }, errorRules: serverErrorRules()))
    }

    @Test("GET v1/me/rewards goes through HTTPClient with the app's headers")
    func allowed() async throws {
        transport.on("GET v1/me/rewards", .json(status: 200, body: #"{"items":[]}"#))

        let response = try await makeBridge().send(method: "GET", path: "v1/me/rewards", body: nil)

        #expect(response == CollectionHostResponse(status: 200, body: #"{"items":[]}"#))
        let request = try #require(transport.requests.first)
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer secret-token")
        #expect(request.value(forHTTPHeaderField: "X-Installation-Id") == "install-1")
    }

    @Test(
        "anything else is refused without a request",
        arguments: [
            ("POST", "v1/me/rewards"), ("PUT", "v1/me/rewards"), ("DELETE", "v1/me/rewards"), ("get", "v1/me/rewards"),
            ("GET", "/v1/me/rewards"), ("GET", "v1/me/rewards/"), ("GET", "v1/me/rewards?x=1"), ("GET", "v1/me/rewards\n"),
            ("GET", "v1/me/rewards/../cart"), ("GET", "v1/me"), ("GET", "v1/rewards"), ("GET", "v1/me/cart"),
            ("GET", "v1/me/credit"), ("GET", "v1/features"), ("POST", "v1/auth/refresh"),
            ("GET", "https://evil.test/v1/me/rewards"),
        ])
    func refused(method: String, path: String) async throws {
        let bridge = try makeBridge()
        await #expect(throws: CollectionNotAllowedError.self) {
            try await bridge.send(method: method, path: path, body: nil)
        }
        #expect(transport.requests.isEmpty)
    }

    @Test("a body is refused")
    func body() async throws {
        let bridge = try makeBridge()
        await #expect(throws: CollectionNotAllowedError.self) {
            try await bridge.send(method: "GET", path: "v1/me/rewards", body: "{}")
        }
        #expect(transport.requests.isEmpty)
    }

    @Test("HTTP error status and body are returned as is", arguments: [403, 426, 500])
    func errorStatus(status: Int) async throws {
        transport.on("GET v1/me/rewards", .json(status: status, body: #"{"error":{"code":"x"}}"#))

        let response = try await makeBridge().send(method: "GET", path: "v1/me/rewards", body: nil)

        #expect(response == CollectionHostResponse(status: status, body: #"{"error":{"code":"x"}}"#))
    }

    @Test("401 with no usable refresh reports the lost session and gives the page the status")
    func lostSession() async throws {
        transport.on("GET v1/me/rewards", .json(status: 401, body: #"{"error":{"code":"unauthorized"}}"#))

        let response = try await makeBridge().send(method: "GET", path: "v1/me/rewards", body: nil)

        #expect(response.status == 401)
        #expect(unauthorized.values == ["secret-token"])
    }

    @Test("no connection is a CollectionNetworkError")
    func offline() async throws {
        transport.on("GET v1/me/rewards", .failure(.notConnectedToInternet))
        let bridge = try makeBridge()
        await #expect(throws: CollectionNetworkError.self) {
            try await bridge.send(method: "GET", path: "v1/me/rewards", body: nil)
        }
    }

    @Test("cancelling the page's task cancels the request")
    func cancel() async throws {
        let hanging = HangingTransport()
        let bridge = try makeBridge(transport: hanging)
        let task = Task { try await bridge.send(method: "GET", path: "v1/me/rewards", body: nil) }
        while !hanging.isStarted { await Task.yield() }

        task.cancel()

        await #expect(throws: CancellationError.self) { try await task.value }
        #expect(hanging.isCancelled)
    }
}

final class HangingTransport: HTTPTransport {
    private let state = Mutex((started: false, cancelled: false))

    var isStarted: Bool { state.withLock { $0.started } }
    var isCancelled: Bool { state.withLock { $0.cancelled } }

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        state.withLock { $0.started = true }
        do {
            try await Task.sleep(for: .seconds(60))
        } catch {
            state.withLock { $0.cancelled = true }
            throw URLError(.cancelled)
        }
        throw URLError(.timedOut)
    }
}
