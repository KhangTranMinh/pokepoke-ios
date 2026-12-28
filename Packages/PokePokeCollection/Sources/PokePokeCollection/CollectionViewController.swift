// Flutter là Objective-C chưa khai báo concurrency (vd. FlutterMethodNotImplemented là biến toàn cục).
@preconcurrency import Flutter
import SwiftUI
import UIKit

/// Một lần mở trang bộ sưu tập: một Flutter engine riêng.
/// App chính đóng màn khi nhận `onClose`; thư viện tự huỷ request khi màn bị đóng.
public final class CollectionViewController: UIViewController {
    private let bridge: CollectionBridge
    private var engine: FlutterEngine?
    private var channel: FlutterMethodChannel?
    private var page: FlutterViewController?

    public init(
        hostApi: any CollectionHostApi, config: CollectionConfig,
        onClose: @escaping @MainActor () -> Void,
        onScreenViewed: @escaping @MainActor (String) -> Void = { _ in }
    ) {
        bridge = CollectionBridge(hostApi: hostApi, config: config, onClose: onClose, onScreenViewed: onScreenViewed)
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override public func viewDidLoad() {
        super.viewDidLoad()
        let engine = FlutterEngine(name: "pokepoke.collection", project: nil, allowHeadlessExecution: false)
        engine.run()
        let channel = FlutterMethodChannel(name: collectionChannelName, binaryMessenger: engine.binaryMessenger)
        channel.setMethodCallHandler { [weak self] call, result in
            guard let self else { return }
            bridge.handle(method: call.method, arguments: call.arguments) { reply in result(reply.flutterValue) }
        }
        let page = FlutterViewController(engine: engine, nibName: nil, bundle: nil)
        addChild(page)
        page.view.frame = view.bounds
        page.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(page.view)
        page.didMove(toParent: self)
        self.engine = engine
        self.channel = channel
        self.page = page
        applyBackground()
    }

    override public var preferredStatusBarStyle: UIStatusBarStyle {
        bridge.config.darkTheme ? .lightContent : .darkContent
    }

    override public func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        if isBeingDismissed || isMovingFromParent { close() }
    }

    /// Đổi ngôn ngữ / màu khi trang đang mở.
    public func update(config: CollectionConfig) {
        guard config != bridge.config else { return }
        bridge.config = config
        channel?.invokeMethod("config", arguments: config.flutterValue)
        applyBackground()
        setNeedsStatusBarAppearanceUpdate()
    }

    /// Huỷ request và engine. Gọi nhiều lần cũng được.
    public func close() {
        bridge.close()
        channel?.setMethodCallHandler(nil)
        channel = nil
        page?.willMove(toParent: nil)
        page?.view.removeFromSuperview()
        page?.removeFromParent()
        page = nil
        engine?.destroyContext()
        engine = nil
    }

    // Nền trước khung hình đầu tiên, như PageColors.background.
    private func applyBackground() {
        let color =
            bridge.config.darkTheme
            ? UIColor(red: 0x0F / 255, green: 0x11 / 255, blue: 0x14 / 255, alpha: 1)
            : UIColor(red: 0xF4 / 255, green: 0xF5 / 255, blue: 0xF7 / 255, alpha: 1)
        view.backgroundColor = color
        page?.view.backgroundColor = color
    }
}

/// Trang cho SwiftUI, đẩy vào stack điều hướng và ẩn thanh của hệ thống.
public struct CollectionPage: UIViewControllerRepresentable {
    private let hostApi: any CollectionHostApi
    private let config: CollectionConfig
    private let onClose: @MainActor () -> Void
    private let onScreenViewed: @MainActor (String) -> Void

    public init(
        hostApi: any CollectionHostApi, config: CollectionConfig,
        onClose: @escaping @MainActor () -> Void,
        onScreenViewed: @escaping @MainActor (String) -> Void = { _ in }
    ) {
        self.hostApi = hostApi
        self.config = config
        self.onClose = onClose
        self.onScreenViewed = onScreenViewed
    }

    public func makeUIViewController(context: Context) -> CollectionViewController {
        CollectionViewController(
            hostApi: hostApi, config: config, onClose: onClose, onScreenViewed: onScreenViewed)
    }

    public func updateUIViewController(_ controller: CollectionViewController, context: Context) {
        controller.update(config: config)
    }

    public static func dismantleUIViewController(_ controller: CollectionViewController, coordinator: ()) {
        controller.close()
    }
}

extension CollectionConfig {
    var flutterValue: [String: Any] {
        [
            "language": language,
            "darkTheme": darkTheme,
            "themeId": themeId as Any? ?? NSNull(),
            "startPath": startPath,
            "showBadge": showBadge,
        ]
    }
}

extension CollectionReply {
    var flutterValue: Any? {
        switch self {
        case .done: nil
        case .config(let config): config.flutterValue
        case .response(let response):
            ["status": response.status, "body": response.body as Any? ?? NSNull()] as [String: Any]
        case .failure(let code): FlutterError(code: code, message: nil, details: nil)
        case .notImplemented: FlutterMethodNotImplemented
        }
    }
}
