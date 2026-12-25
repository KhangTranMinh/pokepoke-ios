import AppCommon
import Core
import Networking
import TestSupport
import Testing

@testable import AppShell

@Suite("Container feature flags (api.md §13)")
@MainActor struct ContainerFeatureFlagsTests {
    @Test("login and logout reload the flags")
    func userChange() async throws {
        let repository = FakeFeatureFlagsRepository()
        repository.enqueue(.success(["quiz": true]))
        repository.enqueue(.success(["quiz": false]))
        let auth = FakeAuthRepository()
        auth.loginResult = .success(Fixtures.session())
        let container = try makeContainer(onboarded: true, loggedIn: false, auth: auth, featureFlags: repository)

        try await container.session.login(googleIdToken: "g")
        await container.featureFlags.waitForPendingLoad()
        #expect(repository.fetchCount == 1)
        #expect(container.featureFlags.isEnabled(.quiz))

        await container.session.logout()
        await container.featureFlags.waitForPendingLoad()
        #expect(repository.fetchCount == 2)
        #expect(!container.featureFlags.isEnabled(.quiz))
    }

    @Test("403 feature_disabled from any request turns the flag off and reloads")
    func featureDisabled() async throws {
        let repository = FakeFeatureFlagsRepository(cached: ["quiz": true])
        let container = try makeContainer(onboarded: true, loggedIn: true, featureFlags: repository)
        let relay = FeatureDisabledRelay()
        let flags = container.featureFlags
        relay.set { key in await flags.disable(key: key) }
        let transport = FakeTransport()
        transport.on(
            "GET v1/quizzes/random", .json(status: 403, body: #"{"error":{"code":"feature_disabled","feature":"quiz"}}"#))
        let client = HTTPClient(
            baseURL: container.config.baseURL, transport: transport, headers: { [:] }, token: { "abc" },
            onUnauthorized: { _ in }, errorRules: .backend(onFeatureDisabled: { await relay.notify($0) }))
        _ = try? await client.send(HTTPRequest(.get, "v1/quizzes/random"))
        #expect(!flags.isEnabled(.quiz))
        #expect(repository.cached()["quiz"] == false)
        await flags.waitForPendingLoad()
        #expect(repository.fetchCount == 1)
    }
}
