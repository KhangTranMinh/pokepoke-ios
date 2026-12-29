import DesignSystem
import Networking

/// Việc trang bộ sưu tập nhờ app làm (`CollectionCallbacks`, pokepoke-crossplatform/docs/host-api.md).
public struct CollectionPageActions: Sendable {
    public let close: @MainActor @Sendable () -> Void
    public let screenViewed: @MainActor @Sendable (_ screen: String) -> Void

    public init(
        close: @escaping @MainActor @Sendable () -> Void,
        screenViewed: @escaping @MainActor @Sendable (String) -> Void
    ) {
        self.close = close
        self.screenViewed = screenViewed
    }
}

/// - theme: giao diện hệ đang hưởng (api.md §20); trang nhận màu từ nó.
public typealias CollectionPageFactory =
    @MainActor (_ client: HTTPClient, _ language: String, _ theme: PokeTheme, _ actions: CollectionPageActions) ->
    EmbeddedPage
