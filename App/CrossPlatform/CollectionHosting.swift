import CollectionHost
import EmbeddedShared
import Networking

/// Nối trang Flutter (`CollectionHost`, link framework) vào `RootView`. Chỉ App target biết cả hai.
@MainActor enum CollectionHosting {
    static func makePage(
        client: HTTPClient, language: String, themeId: String?, actions: CollectionPageActions
    ) -> EmbeddedPage {
        let page = CollectionPageViewController(
            client: client, language: language, themeId: themeId, showBadge: PageBadge.isShown, onClose: actions.close,
            onScreenViewed: actions.screenViewed)
        return EmbeddedPage(controller: page, close: page.close)
    }
}
