import EmbeddedShared
import Networking
import RewardsHost

/// Nối trang CMP (`RewardsHost`, link framework) vào `RootView`. Chỉ App target biết cả hai.
@MainActor enum RewardsHosting {
    static func makePage(
        client: HTTPClient, language: String, startPath: String, themeId: String?, actions: RewardsPageActions
    ) -> EmbeddedPage {
        let page = RewardsPageViewController(
            client: client, language: language, startPath: startPath, themeId: themeId, showBadge: PageBadge.isShown,
            onClose: actions.close,
            onOpenTopup: actions.openTopup, onCreditChanged: actions.creditChanged,
            onScreenViewed: actions.screenViewed)
        return EmbeddedPage(controller: page, close: page.close)
    }
}
