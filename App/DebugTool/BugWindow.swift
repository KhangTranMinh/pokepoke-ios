import Core
import RewardsHost
import SwiftUI
import UIKit

/// Window phủ toàn màn, trong suốt: chỉ giữ chạm vào nút con bọ và debug menu; chạm chỗ khác rơi xuống app.
final class PassthroughWindow: UIWindow {
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let hit = super.hitTest(point, with: event)
        return hit === rootViewController?.view ? nil : hit
    }
}

enum BugSide: String, Equatable { case left, right }

/// Vị trí con bọ: bám mép trái / phải; chiều dọc lưu theo tỉ lệ 0...1 của vùng an toàn (đúng cả khi xoay / iPad đổi cỡ).
struct BugPlacement: Equatable {
    var side: BugSide
    var fraction: Double

    static let standard = BugPlacement(side: .right, fraction: 0.7)
    static let size: CGFloat = 48
    static let margin: CGFloat = 8
    /// Mép phải chừa góc dưới cho nút chat của app (trên thanh tab), để con bọ không che.
    static let chatReserve: CGFloat = 128
    static let sideKey = "debugtool.bug_side"
    static let fractionKey = "debugtool.bug_fraction"

    /// Vùng tâm nút được phép nằm.
    private static func area(_ bounds: CGRect, _ insets: UIEdgeInsets) -> CGRect {
        let inset = margin + size / 2
        let area = bounds.inset(by: insets).insetBy(dx: inset, dy: inset)
        return area.isNull || area.isEmpty ? CGRect(x: bounds.midX, y: bounds.midY, width: 0, height: 0) : area
    }

    func center(in bounds: CGRect, insets: UIEdgeInsets) -> CGPoint {
        let a = Self.area(bounds, insets)
        let y = a.minY + a.height * min(max(fraction, 0), 1)
        guard side == .right else { return CGPoint(x: a.minX, y: y) }
        return CGPoint(x: a.maxX, y: min(y, max(a.minY, a.maxY - Self.chatReserve)))
    }

    /// Thả nút tại `point` → bám mép gần nhất.
    static func snapped(_ point: CGPoint, in bounds: CGRect, insets: UIEdgeInsets) -> BugPlacement {
        let a = area(bounds, insets)
        let fraction = a.height > 0 ? min(max((point.y - a.minY) / a.height, 0), 1) : 0.5
        return BugPlacement(side: point.x < bounds.midX ? .left : .right, fraction: fraction)
    }

    static func load(_ store: any KeyValueStore) -> BugPlacement {
        guard let side = store.string(sideKey).flatMap(BugSide.init(rawValue:)),
            let fraction = store.string(fractionKey).flatMap(Double.init)
        else { return standard }
        return BugPlacement(side: side, fraction: fraction)
    }

    func save(_ store: any KeyValueStore) {
        store.set(side.rawValue, Self.sideKey)
        store.set(String(fraction), Self.fractionKey)
    }
}

/// Root của PassthroughWindow: nút con bọ (kéo thả, bám mép, nhấn giữ để ẩn tới lần mở app sau), bấm → debug menu.
final class BugViewController: UIViewController, UIAdaptivePresentationControllerDelegate {
    private let context: DebugContext
    private let log: NetworkLog
    private let store: any KeyValueStore = UserDefaultsStore()
    private let button = UIButton(type: .system)
    private lazy var placement = BugPlacement.load(store)
    private var dragging = false

    init(context: DebugContext, log: NetworkLog) {
        self.context = context
        self.log = log
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        var config = UIButton.Configuration.filled()
        config.image = UIImage(systemName: "ladybug.fill")
        config.cornerStyle = .capsule
        config.baseBackgroundColor = .systemRed
        config.baseForegroundColor = .white
        button.configuration = config
        button.frame.size = CGSize(width: BugPlacement.size, height: BugPlacement.size)
        button.layer.shadowColor = UIColor.black.cgColor
        button.layer.shadowOpacity = 0.3
        button.layer.shadowRadius = 4
        button.layer.shadowOffset = CGSize(width: 0, height: 2)
        button.accessibilityIdentifier = "debugtool_bug"
        button.accessibilityLabel = "Debug tool"
        button.addAction(UIAction { [weak self] _ in self?.openMenu() }, for: .primaryActionTriggered)
        button.addGestureRecognizer(UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:))))
        let longPress = UILongPressGestureRecognizer(target: self, action: #selector(handleLongPress(_:)))
        longPress.minimumPressDuration = 0.8
        button.addGestureRecognizer(longPress)
        view.addSubview(button)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if !dragging { button.center = placement.center(in: view.bounds, insets: view.safeAreaInsets) }
    }

    @objc private func handlePan(_ gesture: UIPanGestureRecognizer) {
        switch gesture.state {
        case .began, .changed:
            dragging = true
            button.center = gesture.location(in: view)
        case .ended, .cancelled, .failed:
            dragging = false
            placement = .snapped(button.center, in: view.bounds, insets: view.safeAreaInsets)
            placement.save(store)
            UIView.animate(withDuration: 0.25) {
                self.button.center = self.placement.center(in: self.view.bounds, insets: self.view.safeAreaInsets)
            }
        default:
            break
        }
    }

    @objc private func handleLongPress(_ gesture: UILongPressGestureRecognizer) {
        if gesture.state == .began { button.isHidden = true }  // ẩn tới lần mở app sau
    }

    private func openMenu() {
        guard presentedViewController == nil else { return }
        let menu = DebugMenuView(
            context: context, log: log,
            close: { [weak self] in self?.closeMenu(then: nil) },
            openURL: { [weak self] url in self?.closeMenu { self?.context.open(url) } },
            openRewardsTrial: { [weak self] in self?.closeMenu { self?.openRewardsTrial() } }
        )
        let host = UIHostingController(rootView: menu)
        host.presentationController?.delegate = self
        view.window?.makeKey()  // để ô nhập trong menu nhận bàn phím
        present(host, animated: true)
    }

    private func closeMenu(then action: (() -> Void)?) {
        dismiss(animated: true) { [weak self] in
            self?.restoreAppKeyWindow()
            action?()
        }
    }

    /// Trang kho quà thử, toàn màn hình trên window của debug tool.
    private func openRewardsTrial() {
        guard let page = context.makeRewardsTrial({ [weak self] reason in self?.closeRewardsTrial(reason) }) else { return }
        view.window?.makeKey()
        present(page, animated: true)
    }

    private func closeRewardsTrial(_ reason: RewardsCloseReason) {
        dismiss(animated: true) { [weak self] in
            self?.restoreAppKeyWindow()
            if reason == .sessionLost { self?.context.presentLogin() }
        }
    }

    /// Vuốt sheet xuống để đóng.
    func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
        restoreAppKeyWindow()
    }

    private func restoreAppKeyWindow() {
        view.window?.windowScene?.windows.first { !($0 is PassthroughWindow) }?.makeKey()
    }
}
