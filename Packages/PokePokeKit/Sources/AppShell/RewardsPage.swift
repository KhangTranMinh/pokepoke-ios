import Core
import Localization
import Networking
import SwiftUI
import UIKit

/// Trang nhúng đã dựng. `close` huỷ request đang chạy, gọi khi trang bị gỡ khỏi stack.
public struct EmbeddedPage {
    public let controller: UIViewController
    public let close: @MainActor () -> Void

    public init(controller: UIViewController, close: @escaping @MainActor () -> Void) {
        self.controller = controller
        self.close = close
    }
}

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
public typealias RewardsPageFactory =
    @MainActor (_ client: HTTPClient, _ language: String, _ startPath: String, _ actions: RewardsPageActions) ->
    EmbeddedPage

extension AppContainer {
    /// Tạo mới mỗi lần mở trang. Callback của trang đã đóng (chạy muộn) không điều hướng nữa.
    func makeRewardsPageActions() -> RewardsPageActions {
        let ticket = credit.ticket()
        return RewardsPageActions(
            close: { [weak self] in
                guard let router = self?.router, router.isRewardsShown else { return }
                router.explorePath.removeLast()
            },
            openTopup: { [weak self] in
                guard let self, router.isRewardsShown else { return }
                // Cờ `topup` tắt: ở lại trang và báo (đẩy route thì Router sẽ đưa về Home).
                guard featureFlags.isEnabled(.topup) else {
                    router.isFeaturePausedPresented = true
                    return
                }
                router.push(.store)
            },
            creditChanged: { [weak self] balance in self?.credit.update(balance: balance, ticket: ticket) },
            screenViewed: { [weak self] name in
                guard let self, router.explorePath.contains(where: \.isRewards), let screen = AppScreen(rawValue: name),
                    screen == .rewards || screen == .cart
                else { return }
                // Đặt cả khi đang ở màn khác trên trang (nạp credit): quay lại thì ghi đúng màn.
                router.rewardsScreen = screen
            })
    }

    /// Trang vừa bị gỡ. Đơn đổi quà có thể đã gửi mà chưa kịp báo số dư: tải lại (host-api.md).
    func rewardsPageClosed() async {
        guard featureFlags.isEnabled(.creditBalance) else { return }
        await credit.refresh()
    }
}

/// Kho quà toàn màn hình trong stack của tab Explore: thanh điều hướng và thanh tab ẩn, trang tự vẽ nút đóng / quay lại.
/// Push (không `fullScreenCover`) để mở màn nạp credit đè lên rồi Back về đúng trang.
struct RewardsScreen: View {
    let container: AppContainer
    let startPath: String
    let make: RewardsPageFactory

    var body: some View {
        Group {
            if let client = container.httpClient {
                EmbeddedPageView(
                    make: { make(client, L10n.language, startPath, container.makeRewardsPageActions()) },
                    closed: { Task { await container.rewardsPageClosed() } })
            }
        }
        .ignoresSafeArea()  // trang tự chừa safe area
        .toolbar(.hidden, for: .navigationBar)
    }
}

/// Giữ trang nhúng đúng một lần cho tới khi SwiftUI gỡ view (bị màn khác đè lên thì vẫn còn).
struct EmbeddedPageView: UIViewControllerRepresentable {
    let make: @MainActor () -> EmbeddedPage
    let closed: @MainActor () -> Void

    func makeUIViewController(context: Context) -> EmbeddedPageController {
        EmbeddedPageController(page: make(), closed: closed)
    }

    func updateUIViewController(_ controller: EmbeddedPageController, context: Context) {}

    static func dismantleUIViewController(_ controller: EmbeddedPageController, coordinator: ()) {
        controller.close()
    }
}

final class EmbeddedPageController: UIViewController {
    private let page: EmbeddedPage
    private let closed: @MainActor () -> Void
    private var isClosed = false
    /// Vuốt để quay lại đã tắt, bật lại khi rời màn.
    private var disabledGestures: [UIGestureRecognizer] = []

    init(page: EmbeddedPage, closed: @escaping @MainActor () -> Void) {
        self.page = page
        self.closed = closed
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func viewDidLoad() {
        super.viewDidLoad()
        let child = page.controller
        addChild(child)
        child.view.frame = view.bounds
        child.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(child.view)
        child.didMove(toParent: self)
    }

    /// Vuốt cạnh sẽ gỡ cả trang từ màn trong (giỏ, đang gửi đơn): tắt, dùng nút của trang.
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard let navigationController else { return }
        var gestures = [navigationController.interactivePopGestureRecognizer]
        if #available(iOS 26, *) { gestures.append(navigationController.interactiveContentPopGestureRecognizer) }
        disabledGestures = gestures.compactMap { $0 }.filter(\.isEnabled)
        for gesture in disabledGestures { gesture.isEnabled = false }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        for gesture in disabledGestures { gesture.isEnabled = true }
        disabledGestures = []
    }

    func close() {
        guard !isClosed else { return }
        isClosed = true
        page.close()
        closed()
    }
}
