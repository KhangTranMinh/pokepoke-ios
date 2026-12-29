import DesignSystem
import EmbeddedShared
import Foundation
import Networking
import PokePokeRewards
import TestSupport
import Testing
import UIKit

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
            client: client, language: "en", startPath: "rewards", theme: .standard, showBadge: showBadge,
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
        #expect(config.colors.accent == 0xBE1E37)
        #expect(config.startPath == "rewards")
    }

    private func shownPage(_ made: CallRecorder<String>) throws -> RewardsPageViewController {
        let page = try makePage(transport: FakeTransport())
        page.makePage = { config in
            made.record("\(config.startPath) \(String(config.colors.accent, radix: 16))")
            return UIViewController()
        }
        page.loadViewIfNeeded()
        page.viewIsAppearing(false)
        return page
    }

    private let fire = PokeTheme(kind: .fire)

    @Test("the page gets every role of the app's palette")
    func colours() throws {
        let colors = try makePage(transport: FakeTransport()).config.colors
        let p = EmbeddedPalette(theme: .standard, isDark: false)
        #expect(
            [
                colors.background, colors.surface, colors.inset, colors.text, colors.muted, colors.outline,
                colors.accent, colors.onAccent, colors.container, colors.onContainer, colors.gold, colors.error,
            ] == [
                p.background, p.surface, p.inset, p.text, p.muted, p.outline, p.accent, p.onAccent, p.container,
                p.onContainer, p.gold, p.error,
            ])
    }

    @Test("a new theme rebuilds the page on the screen it last reported; the same one does not")
    func recolour() async throws {
        let made = CallRecorder<String>()
        let page = try shownPage(made)
        page.apply(theme: .standard)
        page.callbacks.onScreenViewed(screen: "cart")
        await drainMainActor()
        page.apply(theme: fire)
        #expect(made.values == ["rewards be1e37", "rewards/cart b24700"])
        page.callbacks.onScreenViewed(screen: "cart")  // trang mới báo lại màn của nó
        await drainMainActor()
        #expect(events.values == ["screen cart"])
        #expect(page.children.count == 1)
    }

    @Test("an exchange is never interrupted: the colours wait until the page moves on")
    func exchange() async throws {
        let made = CallRecorder<String>()
        let page = try shownPage(made)
        page.callbacks.onScreenViewed(screen: "cart")
        await drainMainActor()
        _ = page.bridge.start(method: "POST", path: "v1/me/checkout", body: "{}") { _ in }
        page.apply(theme: fire)
        await drainMainActor()
        page.apply(theme: fire)
        #expect(made.values == ["rewards be1e37"])
        page.callbacks.onScreenViewed(screen: "rewards")
        await drainMainActor()
        #expect(made.values == ["rewards be1e37", "rewards b24700"])
    }

    @Test("nothing is rebuilt in the background (iOS flips light and dark for its snapshots)")
    func background() throws {
        let made = CallRecorder<String>()
        let page = try shownPage(made)
        page.isInBackground = { true }
        page.apply(theme: fire)
        #expect(made.values.count == 1)
        page.isInBackground = { false }
        page.apply(theme: fire)
        #expect(made.values.count == 2)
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
