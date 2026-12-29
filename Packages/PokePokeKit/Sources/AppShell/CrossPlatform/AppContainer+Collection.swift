import AnalyticsDomain
import DesignSystem
import EmbeddedShared
import Localization
import Navigation

/// Nối trang bộ sưu tập (Flutter) với app. Trang chỉ đọc: đóng nó không phải tải lại gì.
extension AppContainer {
    /// nil khi container không có client thật (test).
    func makeCollectionScreen(make: @escaping CollectionPageFactory) -> EmbeddedPageScreen? {
        guard let client = httpClient else { return nil }
        return EmbeddedPageScreen(
            make: { make(client, L10n.language, PokeTheme(id: self.appearance.themeId), self.makeCollectionPageActions()) },
            closed: {})
    }

    func makeCollectionPageActions() -> CollectionPageActions {
        CollectionPageActions(
            close: { [weak self] in
                guard let router = self?.router, router.isCollectionShown else { return }
                router.explorePath.removeLast()
            },
            screenViewed: { [weak self] name in
                guard let router = self?.router, router.explorePath.contains(.collection),
                    ScreenName(rawValue: name) == .collection
                else { return }
                router.isCollectionReported = true
            })
    }
}
