import Networking

/// Việc trang kho quà nhờ app làm (`HostCallbacks`, pokepoke-crossplatform/docs/host-api.md).
public struct RewardsPageActions: Sendable {
    public let close: @MainActor @Sendable () -> Void
    public let openTopup: @MainActor @Sendable () -> Void
    public let creditChanged: @MainActor @Sendable (_ balance: Int) -> Void
    public let screenViewed: @MainActor @Sendable (_ screen: String) -> Void

    public init(
        close: @escaping @MainActor @Sendable () -> Void, openTopup: @escaping @MainActor @Sendable () -> Void,
        creditChanged: @escaping @MainActor @Sendable (Int) -> Void,
        screenViewed: @escaping @MainActor @Sendable (String) -> Void
    ) {
        self.close = close
        self.openTopup = openTopup
        self.creditChanged = creditChanged
        self.screenViewed = screenViewed
    }
}

/// - startPath: "rewards" hoặc "rewards/cart".
/// - themeId: giao diện đang hưởng (api.md §20); nil = mặc định.
public typealias RewardsPageFactory =
    @MainActor (
        _ client: HTTPClient, _ language: String, _ startPath: String, _ themeId: String?,
        _ actions: RewardsPageActions
    ) ->
    EmbeddedPage
