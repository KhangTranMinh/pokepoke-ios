import Testing
import UIKit

@testable import EmbeddedShared

@MainActor
struct EmbeddedPageControllerTests {
    @Test("the page fills the controller that holds it")
    func containsPage() {
        let content = UIViewController()
        let controller = EmbeddedPageController(page: EmbeddedPage(controller: content, close: {}), closed: {})
        controller.loadViewIfNeeded()
        #expect(content.parent === controller)
        #expect(content.view.superview === controller.view)
        #expect(content.view.frame == controller.view.bounds)
    }

    @Test("closing tells the page first, then the app, and only once")
    func closesOnce() {
        var calls: [String] = []
        let page = EmbeddedPage(controller: UIViewController(), close: { calls.append("page") })
        let controller = EmbeddedPageController(page: page, closed: { calls.append("app") })
        controller.close()
        controller.close()
        #expect(calls == ["page", "app"])
    }
}
