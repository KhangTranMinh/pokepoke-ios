import TestSupport
import Testing

@testable import AppShell

/// Phần còn lại của `AppLifecycle` được kiểm qua container: heartbeat, sự kiện, quyền notification, cập nhật.
@Suite("AppLifecycle")
@MainActor struct AppLifecycleTests {
    @Test("coming to the foreground sends the heartbeat and loads the flags")
    func foreground() async throws {
        let heartbeat = FakeHeartbeatRepository()
        let flags = FakeFeatureFlagsRepository()
        let container = try makeContainer(onboarded: true, loggedIn: false, heartbeat: heartbeat, featureFlags: flags)
        container.lifecycle.enterForeground()
        while heartbeat.sent.isEmpty || flags.fetchCount == 0 { await Task.yield() }
        #expect(heartbeat.sent.count == 1)
        #expect(flags.fetchCount == 1)
    }
}
