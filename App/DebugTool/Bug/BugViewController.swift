import Storage
import SwiftUI
import UIKit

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
            openURL: { [weak self] url in self?.closeMenu { self?.context.open(url) } }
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

    /// Vuốt sheet xuống để đóng.
    func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
        restoreAppKeyWindow()
    }

    private func restoreAppKeyWindow() {
        view.window?.windowScene?.windows.first { !($0 is PassthroughWindow) }?.makeKey()
    }
}
