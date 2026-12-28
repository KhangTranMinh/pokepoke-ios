import Foundation
import Networking
import TestSupport
import Testing

@testable import RewardsHost

@MainActor
struct RewardsPageTests {
    private let events = CallRecorder<String>()
    private let replies = CallRecorder<RewardsReply>()

    private func makePage(transport: any HTTPTransport, showBadge: Bool = false) throws -> RewardsPageViewController {
        let client = HTTPClient(
            baseURL: try #require(URL(string: "https://example.test/")), transport: transport, headers: { [:] },
            token: { "t" }, onUnauthorized: { _ in }, errorRules: serverErrorRules())
        return RewardsPageViewController(
            client: client, language: "en", startPath: "rewards", showBadge: showBadge,
            onClose: { [events] in events.record("close") },
            onOpenTopup: { [events] in events.record("topup") },
            onCreditChanged: { [events] in events.record("credit \($0)") },
            onScreenViewed: { [events] in events.record("screen \($0)") })
    }

    private func drainMainActor() async {
        for _ in 0..<5 { await Task { @MainActor in }.value }
    }

    @Test("the page config carries the app's values, with the tester badge on or off", arguments: [true, false])
    func badge(shown: Bool) throws {
        let config = try makePage(transport: FakeTransport(), showBadge: shown).config
        #expect(config.showBadge == shown)
        #expect(config.language == "en")
        #expect(config.startPath == "rewards")
    }

    @Test("page callbacks arrive on the main actor in the order the page called them")
    func callbacks() async throws {
        let page = try makePage(transport: FakeTransport())

        page.callbacks.onScreenViewed(screen: "cart")
        page.callbacks.onCreditChanged(balance: 45)
        page.callbacks.onOpenTopup()
        page.callbacks.onClose()
        await drainMainActor()

        #expect(events.values == ["screen cart", "credit 45", "topup", "close"])
    }

    @Test("closing the page cancels the running request and silences callbacks")
    func close() async throws {
        let hanging = HangingTransport()
        let page = try makePage(transport: hanging)
        let request = page.bridge.start(method: "GET", path: "v1/rewards", body: nil) { [replies] in replies.record($0) }
        while !hanging.isStarted { await Task.yield() }

        page.callbacks.onCreditChanged(balance: 1)
        page.close()
        page.callbacks.onClose()
        await request.task?.value
        await drainMainActor()

        #expect(hanging.isCancelled)
        #expect(replies.values == [.failure("Cancelled")])
        #expect(events.values.isEmpty)
    }

    @Test("a page that is released is deallocated and cancels its requests")
    func deallocation() async throws {
        let hanging = HangingTransport()
        weak var released: RewardsPageViewController?
        var request: RewardsRequest?
        do {
            let page = try makePage(transport: hanging)
            released = page
            request = page.bridge.start(method: "GET", path: "v1/rewards", body: nil) { [replies] in replies.record($0) }
            while !hanging.isStarted { await Task.yield() }
        }
        await request?.task?.value

        #expect(released == nil)
        #expect(hanging.isCancelled)
    }
}
