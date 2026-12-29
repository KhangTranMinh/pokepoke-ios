import DesignSystem
import EmbeddedShared
import Networking
import PokePokeRewards
import UIKit

/// Trang kho quà (Compose Multiplatform). Nơi mở gọi `close()` khi gỡ trang (huỷ request đang chạy).
/// Info.plist phải có `CADisableMinimumFrameDurationOnPhone`.
///
/// Ngôn ngữ lấy lúc mở trang. Trang CMP nhận màu đúng một lần, nên đổi sáng / tối hay giao diện hệ là dựng lại trang
/// ở màn vừa báo; đang đổi quà thì đợi trang sang màn khác.
public final class RewardsPageViewController: UIViewController {
    typealias MakePage = @MainActor (_ config: HostConfig) -> UIViewController

    let bridge: RewardsBridge
    private(set) lazy var callbacks = RewardsCallbacks(
        close: onClose, openTopup: onOpenTopup, creditChanged: onCreditChanged,
        screenViewed: { [weak self] in self?.pageShowed($0) })
    private let language: String
    private let startPath: String
    private let showBadge: Bool
    private let onClose: @MainActor @Sendable () -> Void
    private let onOpenTopup: @MainActor @Sendable () -> Void
    private let onCreditChanged: @MainActor @Sendable (Int) -> Void
    private let onScreenViewed: @MainActor @Sendable (String) -> Void
    private var theme: PokeTheme
    /// Màn trang báo gần nhất: dựng lại thì mở đúng màn đó.
    private var screen: String?
    private var shownPalette: EmbeddedPalette?
    /// Test thay bằng trang giả.
    var makePage: MakePage?
    /// Lúc app xuống nền, iOS đổi sáng / tối qua lại để chụp ảnh đa nhiệm: không dựng lại vì chuyện đó.
    var isInBackground: @MainActor () -> Bool = { false }

    /// - startPath: "rewards" hoặc "rewards/cart".
    /// - showBadge: nhãn công nghệ cho người test; app chính quyết theo môi trường.
    public init(
        client: HTTPClient, language: String, startPath: String, theme: PokeTheme, showBadge: Bool,
        onClose: @escaping @MainActor @Sendable () -> Void,
        onOpenTopup: @escaping @MainActor @Sendable () -> Void,
        onCreditChanged: @escaping @MainActor @Sendable (_ balance: Int) -> Void,
        onScreenViewed: @escaping @MainActor @Sendable (_ screen: String) -> Void
    ) {
        bridge = RewardsBridge(client: client)
        self.language = language
        self.startPath = startPath
        self.theme = theme
        self.showBadge = showBadge
        self.onClose = onClose
        self.onOpenTopup = onOpenTopup
        self.onCreditChanged = onCreditChanged
        self.onScreenViewed = onScreenViewed
        super.init(nibName: nil, bundle: nil)
        isInBackground = { [weak self] in self?.view.window?.windowScene?.activationState == .background }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    deinit { bridge.close() }

    /// Huỷ mọi request đang chạy, không nhận request và callback mới.
    public func close() {
        bridge.close()
        callbacks.close()
    }

    /// Giao diện hệ đang hưởng vừa đổi.
    public func apply(theme: PokeTheme) {
        self.theme = theme
        recolour()
    }

    private var palette: EmbeddedPalette {
        EmbeddedPalette(theme: theme, isDark: traitCollection.userInterfaceStyle == .dark)
    }

    var config: HostConfig {
        let path =
            switch screen {
            case "cart": "rewards/cart"
            case "rewards": "rewards"
            default: startPath
            }
        return HostConfig(language: language, colors: RewardsPageColors(palette), startPath: path, showBadge: showBadge)
    }

    public override func viewDidLoad() {
        super.viewDidLoad()
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (page: RewardsPageViewController, _) in
            page.recolour()
        }
        NotificationCenter.default.addObserver(
            self, selector: #selector(recolour), name: UIScene.didActivateNotification, object: nil)
    }

    /// `viewIsAppearing`: lúc này trait (sáng / tối) đã đúng.
    public override func viewIsAppearing(_ animated: Bool) {
        super.viewIsAppearing(animated)
        if children.isEmpty { showPage() } else { recolour() }
    }

    private func pageShowed(_ screen: String) {
        // Trang chỉ báo khi đổi màn: báo lại đúng màn cũ là do dựng lại, không chuyển tiếp (không đếm hai lần).
        let isNew = screen != self.screen
        self.screen = screen
        bridge.exchangeLeft()
        if isNew { onScreenViewed(screen) }
        recolour()
    }

    /// Dựng lại trang khi màu đã khác; chưa được thì lần sau (màn mới, hiện lại, app quay lại) xét tiếp.
    @objc private func recolour() {
        guard let page = children.first, palette != shownPalette, !bridge.holdsExchange, !isInBackground() else {
            return
        }
        page.willMove(toParent: nil)
        page.view.removeFromSuperview()
        page.removeFromParent()
        showPage()
    }

    private func showPage() {
        shownPalette = palette
        view.backgroundColor = UIColor(hex: UInt32(palette.background))
        let page =
            makePage?(config)
            ?? RewardsViewControllerKt.RewardsViewController(hostApi: bridge, config: config, callbacks: callbacks)
        addChild(page)
        page.view.frame = view.bounds
        page.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(page.view)
        page.didMove(toParent: self)
    }
}
