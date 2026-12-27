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

/// - themeId: giao diện đang hưởng (api.md §20); nil = mặc định.
public typealias CollectionPageFactory =
    @MainActor (_ client: HTTPClient, _ language: String, _ themeId: String?, _ actions: CollectionPageActions) ->
    EmbeddedPage
