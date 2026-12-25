import Core
import Foundation
import Networking
import Observation
import TestSupport
import Testing

@testable import RewardsHost

@MainActor @Observable
private final class FakeSignIn {
    var isLoggedIn = true
}

@MainActor
struct RewardsPageSessionTests {
    private let signIn = FakeSignIn()
    private let reasons = CallRecorder<RewardsCloseReason>()
    private let replies = CallRecorder<RewardsReply>()

    private func makeSession(client: HTTPClient) -> RewardsPageSession {
        RewardsPageSession(
            client: client, interruption: { [signIn] in signIn.isLoggedIn ? nil : .sessionLost },
            onClose: { [reasons] in reasons.record($0) })
    }

    private func makeClient(_ transport: FakeTransport, signIn: FakeSignIn) throws -> HTTPClient {
        HTTPClient(
            baseURL: try #require(URL(string: "https://example.test/")), transport: transport, headers: { [:] },
            token: { "t" }, onUnauthorized: { _ in await MainActor.run { signIn.isLoggedIn = false } })
    }

    @Test("a 401 during a page request closes the page once as session lost")
    func sessionLost() async throws {
        let transport = FakeTransport()
        transport.on("GET v1/rewards", .json(status: 401, body: "{}"))
        let session = makeSession(client: try makeClient(transport, signIn: signIn))
        session.observeInterruption()

        await session.bridge.start(method: "GET", path: "v1/rewards", body: nil) { [replies] in replies.record($0) }.task?.value
        while reasons.values.isEmpty { await Task.yield() }
        session.close(.userClosed)

        #expect(reasons.values == [.sessionLost])
        #expect(replies.values.count == 1)
    }

    @Test("closing from the page reports once and stops the bridge")
    func userClosed() async throws {
        let session = makeSession(client: try makeClient(FakeTransport(), signIn: signIn))
        session.observeInterruption()

        session.close(.userClosed)
        session.close(.userClosed)
        signIn.isLoggedIn = false
        await session.bridge.start(method: "GET", path: "v1/features", body: nil) { [replies] in replies.record($0) }.task?.value

        #expect(reasons.values == [.userClosed])
        #expect(replies.values == [.failure("Page closed")])
    }

    @Test("a page removed without close cancels requests and reports nothing")
    func disappeared() async throws {
        let session = makeSession(client: try makeClient(FakeTransport(), signIn: signIn))
        session.observeInterruption()

        session.pageDisappeared()
        signIn.isLoggedIn = false
        await session.bridge.start(method: "GET", path: "v1/features", body: nil) { [replies] in replies.record($0) }.task?.value

        #expect(reasons.values.isEmpty)
        #expect(replies.values == [.failure("Page closed")])
    }
}
