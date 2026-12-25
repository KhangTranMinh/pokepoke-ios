import AppCommon
import Core
import Foundation
import Networking
import Synchronization
import TestSupport
import Testing

@testable import RewardsHost

/// `HostCompletion` chỉ Kotlin tạo được nên test gọi `start` (phần Swift của `send`).
struct RewardsBridgeTests {
    let transport = FakeTransport()
    let replies = CallRecorder<RewardsReply>()
    let unauthorized = CallRecorder<String>()

    private func makeClient(
        transport custom: (any HTTPTransport)? = nil, token: String? = "secret-token",
        refresh: TokenRefreshResult = .loggedOut
    ) throws -> HTTPClient {
        HTTPClient(
            baseURL: try #require(URL(string: "https://example.test/")), transport: custom ?? transport,
            headers: { ["X-Installation-Id": "install-1"] }, token: { token },
            onUnauthorized: { [unauthorized] in unauthorized.record($0) },
            refresh: { _ in refresh }, errorRules: .backend())
    }

    private func send(_ bridge: RewardsBridge, _ method: String, _ path: String, body: String? = nil) async {
        await bridge.start(method: method, path: path, body: body) { [replies] in replies.record($0) }.task?.value
    }

    @Test(
        "documented method and path pairs are sent",
        arguments: [
            ("GET", "v1/features"), ("GET", "v1/me/credit"), ("GET", "v1/rewards"), ("GET", "v1/me/cart"),
            ("PUT", "v1/me/cart/items/7"), ("DELETE", "v1/me/cart/items/12"), ("POST", "v1/me/checkout"), ("GET", "v1/me/rewards"),
        ])
    func allowed(method: String, path: String) async throws {
        transport.on("\(method) \(path)", .json(status: 200, body: "{}"))

        await send(RewardsBridge(client: try makeClient()), method, path)

        #expect(replies.values == [.response(status: 200, body: "{}")])
        #expect(transport.requests.count == 1)
    }

    @Test(
        "anything else is refused without a request",
        arguments: [
            ("GET", "v1/me"), ("POST", "v1/auth/refresh"), ("POST", "v1/auth/logout"), ("GET", "v1/me/credit/history"),
            ("POST", "v1/rewards"), ("GET", "v1/me/checkout"), ("PATCH", "v1/me/cart"), ("get", "v1/features"),
            ("GET", "/v1/features"), ("GET", "v1/features/"), ("GET", "v1/features?x=1"), ("GET", "v1/rewards/../me"),
            ("PUT", "v1/me/cart/items/abc"), ("PUT", "v1/me/cart/items/7/x"), ("PUT", "v1/me/cart/items/"),
            ("GET", "https://evil.test/v1/features"), ("GET", "v1/features\n"),
        ])
    func refused(method: String, path: String) async throws {
        await send(RewardsBridge(client: try makeClient()), method, path)

        #expect(replies.values == [.failure("Not allowed: \(method) \(path)")])
        #expect(transport.requests.isEmpty)
    }

    @Test("request goes through HTTPClient with bearer token, client headers and body")
    func goesThroughClient() async throws {
        transport.on("POST v1/me/checkout", .json(status: 200, body: #"{"orderId":31}"#))

        await send(RewardsBridge(client: try makeClient()), "POST", "v1/me/checkout", body: #"{"checkoutId":"a"}"#)

        let request = try #require(transport.requests.first)
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer secret-token")
        #expect(request.value(forHTTPHeaderField: "X-Installation-Id") == "install-1")
        #expect(request.value(forHTTPHeaderField: "Content-Type") == "application/json")
        #expect(request.httpBody == Data(#"{"checkoutId":"a"}"#.utf8))
        #expect(replies.values == [.response(status: 200, body: #"{"orderId":31}"#)])
    }

    @Test("HTTP error status and body are returned as is", arguments: [403, 404, 409, 426, 500])
    func errorStatus(status: Int) async throws {
        let body = #"{"error":{"code":"insufficient_credit","balance":1,"required":2}}"#
        transport.on("POST v1/me/checkout", .json(status: status, body: body))

        await send(RewardsBridge(client: try makeClient()), "POST", "v1/me/checkout")

        #expect(replies.values == [.response(status: status, body: body)])
    }

    @Test(
        "a refused checkout keeps every extra field of the error",
        arguments: [
            #"{"error":{"code":"price_changed","message":"x","rewardIds":[7,3]}}"#,
            #"{"error":{"code":"insufficient_credit","message":"x","balance":45,"required":475}}"#,
        ])
    func checkoutErrorBody(body: String) async throws {
        transport.on("POST v1/me/checkout", .json(status: 409, body: body))

        await send(RewardsBridge(client: try makeClient()), "POST", "v1/me/checkout", body: "{}")

        #expect(replies.values == [.response(status: 409, body: body)])
    }

    @Test("empty body becomes nil")
    func emptyBody() async throws {
        transport.on("DELETE v1/me/cart/items/1", .json(status: 204, body: ""))

        await send(RewardsBridge(client: try makeClient()), "DELETE", "v1/me/cart/items/1")

        #expect(replies.values == [.response(status: 204, body: nil)])
    }

    @Test("401 returns the status to the page and reports the lost session")
    func unauthorizedResponse() async throws {
        transport.on("GET v1/rewards", .json(status: 401, body: "{}"))

        await send(RewardsBridge(client: try makeClient()), "GET", "v1/rewards")

        #expect(replies.values == [.response(status: 401, body: "{}")])
        #expect(unauthorized.values == ["secret-token"])
    }

    @Test("expired token is refreshed and the request is sent again")
    func refreshes() async throws {
        transport.onSequence(
            "GET v1/rewards",
            [.json(status: 401, body: #"{"error":{"code":"token_expired"}}"#), .json(status: 200, body: "{}")])

        await send(RewardsBridge(client: try makeClient(refresh: .refreshed(accessToken: "new"))), "GET", "v1/rewards")

        #expect(replies.values == [.response(status: 200, body: "{}")])
        #expect(transport.requests.count == 2)
    }

    @Test(
        "a failed refresh is reported as the matching reply",
        arguments: [
            (AppError.noConnection, RewardsReply.networkError),
            (AppError.server(status: 503, code: nil), RewardsReply.response(status: 503, body: nil)),
            (AppError.storage, RewardsReply.failure("Request failed")),
        ])
    func refreshFails(error: AppError, expected: RewardsReply) async throws {
        transport.on("GET v1/rewards", .json(status: 401, body: #"{"error":{"code":"token_expired"}}"#))

        await send(RewardsBridge(client: try makeClient(refresh: .failed(error))), "GET", "v1/rewards")

        #expect(replies.values == [expected])
    }

    @Test("offline is a network error")
    func offline() async throws {
        transport.on("GET v1/features", .failure(.notConnectedToInternet))

        await send(RewardsBridge(client: try makeClient()), "GET", "v1/features")

        #expect(replies.values == [.networkError])
    }

    @Test("cancelling the handle cancels the transport request and replies once")
    func cancelRunningRequest() async throws {
        let hanging = HangingTransport()
        let bridge = RewardsBridge(client: try makeClient(transport: hanging))
        let request = bridge.start(method: "GET", path: "v1/rewards", body: nil) { [replies] in replies.record($0) }
        while !hanging.isStarted { await Task.yield() }

        request.cancel()
        await request.task?.value

        #expect(hanging.isCancelled)
        #expect(replies.values == [.failure("Cancelled")])
    }

    @Test("closing cancels every running request and refuses new ones")
    func close() async throws {
        let hanging = HangingTransport()
        let bridge = RewardsBridge(client: try makeClient(transport: hanging))
        let first = bridge.start(method: "GET", path: "v1/rewards", body: nil) { [replies] in replies.record($0) }
        let second = bridge.start(method: "GET", path: "v1/me/cart", body: nil) { [replies] in replies.record($0) }
        while !hanging.isStarted { await Task.yield() }

        bridge.close()
        await first.task?.value
        await second.task?.value
        await send(bridge, "GET", "v1/features")

        #expect(replies.values == [.failure("Cancelled"), .failure("Cancelled"), .failure("Page closed")])
    }

    @Test("a response that arrives after cancellation is dropped")
    func lateResponse() async throws {
        let gate = Gate()
        transport.on("GET v1/rewards", .json(status: 200, body: "{}"))
        transport.hold("GET v1/rewards", until: gate)
        let bridge = RewardsBridge(client: try makeClient())
        let request = bridge.start(method: "GET", path: "v1/rewards", body: nil) { [replies] in replies.record($0) }
        while transport.requests.isEmpty { await Task.yield() }

        request.cancel()
        await gate.open()
        await request.task?.value

        #expect(replies.values == [.failure("Cancelled")])
    }
}

/// Request treo tới khi bị huỷ, như `URLSession.data(for:)`.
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
