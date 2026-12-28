import Networking
import PokePokeRewards
import UIKit

/// Trang kho quà (Compose Multiplatform). Nơi mở gọi `close()` khi gỡ trang (huỷ request đang chạy).
/// Info.plist phải có `CADisableMinimumFrameDurationOnPhone`.
///
/// Ngôn ngữ, sáng / tối và giao diện hệ lấy lúc mở trang, không đổi khi trang đang mở.
public final class RewardsPageViewController: UIViewController {
    let bridge: RewardsBridge
    let callbacks: RewardsCallbacks
    private let language: String
    private let startPath: String
    private let themeId: String?
    private let showBadge: Bool

    /// - startPath: "rewards" hoặc "rewards/cart".
    /// - showBadge: nhãn công nghệ cho người test; app chính quyết theo môi trường.
    public init(
        client: HTTPClient, language: String, startPath: String, themeId: String? = nil, showBadge: Bool,
        onClose: @escaping @MainActor @Sendable () -> Void,
        onOpenTopup: @escaping @MainActor @Sendable () -> Void,
        onCreditChanged: @escaping @MainActor @Sendable (_ balance: Int) -> Void,
        onScreenViewed: @escaping @MainActor @Sendable (_ screen: String) -> Void
    ) {
        bridge = RewardsBridge(client: client)
        callbacks = RewardsCallbacks(
            close: onClose, openTopup: onOpenTopup, creditChanged: onCreditChanged, screenViewed: onScreenViewed)
        self.language = language
        self.startPath = startPath
        self.themeId = themeId
        self.showBadge = showBadge
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    deinit { bridge.close() }

    /// Huỷ mọi request đang chạy, không nhận request và callback mới.
    public func close() {
        bridge.close()
        callbacks.close()
    }

    var config: HostConfig {
        HostConfig(
            language: language, darkTheme: traitCollection.userInterfaceStyle == .dark, themeId: themeId,
            startPath: startPath, showBadge: showBadge)
    }

    /// `viewIsAppearing`: lúc này trait (sáng / tối) đã đúng.
    public override func viewIsAppearing(_ animated: Bool) {
        super.viewIsAppearing(animated)
        guard children.isEmpty else { return }
        let page = RewardsViewControllerKt.RewardsViewController(
            hostApi: bridge,
            config: config,
            callbacks: callbacks
        )
        addChild(page)
        page.view.frame = view.bounds
        page.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(page.view)
        page.didMove(toParent: self)
    }
}
