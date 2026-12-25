import Networking
import PokePokeRewards
import UIKit

/// Trang kho quà (Compose Multiplatform). Mở toàn màn hình; `onClose` được gọi đúng một lần, nơi mở tự dismiss
/// (giữ tham chiếu `weak`). Info.plist phải có `CADisableMinimumFrameDurationOnPhone`.
///
/// Ngôn ngữ và sáng / tối lấy lúc mở trang, không đổi khi trang đang mở.
public final class RewardsPageViewController: UIViewController {
    private let session: RewardsPageSession
    private let language: String
    private let startPath: String
    private var isObserving = false

    public init(
        client: HTTPClient, language: String, startPath: String = "rewards",
        interruption: @escaping @MainActor () -> RewardsCloseReason?,
        onClose: @escaping @MainActor (RewardsCloseReason) -> Void
    ) {
        session = RewardsPageSession(client: client, interruption: interruption, onClose: onClose)
        self.language = language
        self.startPath = startPath
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .fullScreen
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    /// `viewIsAppearing`: lúc này trait (sáng / tối) đã đúng.
    public override func viewIsAppearing(_ animated: Bool) {
        super.viewIsAppearing(animated)
        guard children.isEmpty else { return }
        let page = RewardsViewControllerKt.RewardsViewController(
            hostApi: session.bridge,
            config: HostConfig(
                language: language, darkTheme: traitCollection.userInterfaceStyle == .dark, themeId: nil,
                startPath: startPath),
            // Kotlin giữ callbacks suốt đời trang: closure giữ `weak` để không thành vòng tham chiếu.
            callbacks: RewardsCallbacks(close: { [weak session] in session?.close(.userClosed) })
        )
        addChild(page)
        page.view.frame = view.bounds
        page.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(page.view)
        page.didMove(toParent: self)
    }

    /// Theo dõi từ lúc trang đã hiện xong: dismiss giữa lúc đang present bị UIKit bỏ qua.
    public override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard !isObserving else { return }
        isObserving = true
        session.observeInterruption()
    }

    public override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        if isBeingDismissed { session.pageDisappeared() }
    }
}

/// `HostCallbacks` của trang. Nạp credit, số dư, `screen_viewed` nối ở I29.
private final class RewardsCallbacks: NSObject, HostCallbacks, Sendable {
    private let close: @MainActor @Sendable () -> Void

    init(close: @escaping @MainActor @Sendable () -> Void) {
        self.close = close
    }

    func onClose() {
        Task { @MainActor [close] in close() }
    }

    func onOpenTopup() {}
    func onCreditChanged(balance: Int32) {}
    func onScreenViewed(screen: String) {}
}
