import DesignSystem
import EmbeddedShared
import PokePokeCollection
import TestSupport
import Testing
import UIKit

@testable import CollectionHost

private final class FakeEngine: UIViewController, CollectionEngineController {
    var configs: [CollectionConfig]
    var isClosed = false
    let onClose: @MainActor () -> Void
    let onScreenViewed: @MainActor (String) -> Void

    init(
        config: CollectionConfig, onClose: @escaping @MainActor () -> Void,
        onScreenViewed: @escaping @MainActor (String) -> Void
    ) {
        configs = [config]
        self.onClose = onClose
        self.onScreenViewed = onScreenViewed
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func update(config: CollectionConfig) { configs.append(config) }
    func close() { isClosed = true }
}

private final class Engines {
    var made: [FakeEngine] = []
}

/// Engine thật không bật trong test: chỉ kiểm phần quanh nó.
struct CollectionPageTests {
    private let engines = Engines()
    private let events = CallRecorder<String>()
    private let sleeper = ManualSleeper()

    private func makePage(showBadge: Bool = false) -> CollectionPageViewController {
        let page = CollectionPageViewController(
            language: "vi", theme: PokeTheme(kind: .fire), showBadge: showBadge, onClose: { [events] in events.record("close") },
            onScreenViewed: { [events] in events.record("screen \($0)") },
            sleep: { [sleeper] in try await sleeper.sleep($0) },
            makeEngine: { [engines] config, onClose, onScreenViewed in
                let engine = FakeEngine(config: config, onClose: onClose, onScreenViewed: onScreenViewed)
                engines.made.append(engine)
                return engine
            })
        page.loadViewIfNeeded()
        return page
    }

    private func waitForTimer() async {
        while !sleeper.isWaiting { await Task.yield() }
    }

    @Test("the engine is created when the page appears, once, with the app's config")
    func lazy() {
        let page = makePage()
        #expect(engines.made.isEmpty)
        page.viewIsAppearing(false)
        page.viewIsAppearing(false)
        #expect(engines.made.count == 1)
        #expect(engines.made[0].configs.map(\.language) == ["vi"])
        #expect(engines.made[0].configs.map(\.colors.accent) == [0xB24700])
        #expect(engines.made[0].configs.map(\.startPath) == ["collection"])
        #expect(page.children.first === engines.made[0])
        page.close()
    }

    @Test("the tester badge follows what the app asked for", arguments: [true, false])
    func badge(shown: Bool) {
        let page = makePage(showBadge: shown)
        page.viewIsAppearing(false)
        #expect(engines.made[0].configs.map(\.showBadge) == [shown])
        page.close()
    }

    @Test("the page gets every role of the app's palette, and new ones when the theme changes")
    func colours() {
        let page = makePage()
        page.viewIsAppearing(false)
        page.apply(theme: PokeTheme(kind: .fire))  // không đổi: không gửi lại
        page.apply(theme: .standard)
        let configs = engines.made[0].configs
        let fire = EmbeddedPalette(theme: PokeTheme(kind: .fire), isDark: false)
        let standard = EmbeddedPalette(theme: .standard, isDark: false)
        #expect(configs.map(\.colors) == [CollectionColors(fire), CollectionColors(standard)])
        #expect(configs.last?.colors.accent == 0xBE1E37)
        page.close()
    }

    @Test("page callbacks reach the app, and a page that reports its screen stays")
    func callbacks() async throws {
        let page = makePage()
        page.viewIsAppearing(false)
        await waitForTimer()

        engines.made[0].onScreenViewed("collection")
        sleeper.tick()
        await page.startWatch?.value
        engines.made[0].onClose()

        #expect(events.values == ["screen collection", "close"])
        #expect(page.errorPage == nil)
        #expect(!engines.made[0].isClosed)
        #expect(sleeper.durations == [.seconds(10)])
        page.close()
    }

    @Test("a page that never shows up becomes an error screen, and retry starts a new engine")
    func startFailure() async throws {
        let page = makePage()
        page.viewIsAppearing(false)
        await waitForTimer()

        sleeper.tick()
        await page.startWatch?.value

        #expect(engines.made[0].isClosed)
        #expect(engines.made[0].parent == nil)
        let errorPage = try #require(page.errorPage)
        #expect(page.children == [errorPage])
        page.viewIsAppearing(false)
        #expect(engines.made.count == 1)

        page.retry()
        #expect(engines.made.count == 2)
        #expect(page.errorPage == nil)
        #expect(page.children == [engines.made[1]])
        page.close()
    }

    @Test("closing destroys the engine, stops the timer and never starts again")
    func close() async throws {
        let page = makePage()
        page.viewIsAppearing(false)
        await waitForTimer()

        page.close()
        page.close()
        await page.startWatch?.value
        page.viewIsAppearing(false)

        #expect(engines.made.count == 1)
        #expect(engines.made[0].isClosed)
        #expect(page.children.isEmpty)
        #expect(page.errorPage == nil)
    }

    @Test("switching light / dark while open sends the new config to the page")
    func darkMode() async throws {
        let page = makePage()
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        window.overrideUserInterfaceStyle = .light
        window.rootViewController = page
        window.isHidden = false
        while engines.made.isEmpty { await Task.yield() }

        window.overrideUserInterfaceStyle = .dark
        while engines.made[0].configs.count < 2 { await Task.yield() }

        #expect(engines.made[0].configs.map(\.darkTheme) == [false, true])
        page.close()
        window.isHidden = true
    }
}
