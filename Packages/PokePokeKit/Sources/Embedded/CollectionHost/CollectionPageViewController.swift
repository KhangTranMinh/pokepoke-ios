import DesignSystem
import EmbeddedShared
import Networking
import PokePokeCollection
import SwiftUI
import UIKit

/// Trang bộ sưu tập (Flutter). Engine tạo khi màn hiện, huỷ khi nơi mở gọi `close()`.
///
/// Thư viện không báo engine có chạy được không: trang không báo màn của nó trong `startTimeout` thì coi là hỏng.
/// Màu (sáng / tối, giao diện hệ) đổi ngay khi đang mở; ngôn ngữ lấy lúc mở.
public final class CollectionPageViewController: UIViewController {
    typealias MakeEngine =
        @MainActor (
            _ config: CollectionConfig, _ onClose: @escaping @MainActor () -> Void,
            _ onScreenViewed: @escaping @MainActor (String) -> Void
        ) -> any CollectionEngineController

    private let language: String
    private var theme: PokeTheme
    private let showBadge: Bool
    private let onClose: @MainActor () -> Void
    private let onScreenViewed: @MainActor (String) -> Void
    private let startTimeout: Duration
    private let sleep: @Sendable (Duration) async throws -> Void
    private let makeEngine: MakeEngine

    private var engine: (any CollectionEngineController)?
    private(set) var errorPage: UIViewController?
    private(set) var startWatch: Task<Void, Never>?
    private var isClosed = false

    public convenience init(
        client: HTTPClient, language: String, theme: PokeTheme, showBadge: Bool,
        onClose: @escaping @MainActor () -> Void,
        onScreenViewed: @escaping @MainActor (String) -> Void
    ) {
        let api = CollectionBridge(client: client)
        self.init(
            language: language, theme: theme, showBadge: showBadge, onClose: onClose,
            onScreenViewed: onScreenViewed,
            makeEngine: {
                CollectionViewController(hostApi: api, config: $0, onClose: $1, onScreenViewed: $2)
            })
    }

    init(
        language: String, theme: PokeTheme, showBadge: Bool, onClose: @escaping @MainActor () -> Void,
        onScreenViewed: @escaping @MainActor (String) -> Void, startTimeout: Duration = .seconds(10),
        sleep: @escaping @Sendable (Duration) async throws -> Void = {
            try await Task.sleep(for: $0, clock: .suspending)  // app ngủ thì không tính giờ
        },
        makeEngine: @escaping MakeEngine
    ) {
        self.language = language
        self.theme = theme
        self.showBadge = showBadge
        self.onClose = onClose
        self.onScreenViewed = onScreenViewed
        self.startTimeout = startTimeout
        self.sleep = sleep
        self.makeEngine = makeEngine
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    public override func viewDidLoad() {
        super.viewDidLoad()
        paint()
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (page: CollectionPageViewController, _) in
            page.recolour()
        }
    }

    /// `viewIsAppearing`: lúc này trait (sáng / tối) đã đúng.
    public override func viewIsAppearing(_ animated: Bool) {
        super.viewIsAppearing(animated)
        if engine == nil, errorPage == nil { start() }
    }

    /// Huỷ request và engine, không callback nữa. Gọi nhiều lần cũng được.
    public func close() {
        isClosed = true
        stopEngine()
    }

    /// Giao diện hệ đang hưởng vừa đổi.
    public func apply(theme: PokeTheme) {
        guard theme != self.theme else { return }
        self.theme = theme
        recolour()
    }

    private var palette: EmbeddedPalette {
        EmbeddedPalette(theme: theme, isDark: traitCollection.userInterfaceStyle == .dark)
    }

    private var config: CollectionConfig {
        CollectionConfig(
            language: language, darkTheme: traitCollection.userInterfaceStyle == .dark,
            colors: CollectionColors(palette), showBadge: showBadge)
    }

    private func recolour() {
        paint()
        engine?.update(config: config)
    }

    /// Nền sau trang (thấy lúc engine chưa vẽ) cùng màu nền trang.
    private func paint() { view.backgroundColor = UIColor(hex: UInt32(palette.background)) }

    private func start() {
        guard !isClosed else { return }
        let engine = makeEngine(
            config, { [weak self] in self?.pageAskedToClose() }, { [weak self] in self?.pageShown($0) })
        self.engine = engine
        embed(engine)
        startWatch = Task { [weak self, sleep, startTimeout] in
            guard (try? await sleep(startTimeout)) != nil, !Task.isCancelled else { return }
            self?.startFailed()
        }
    }

    private func pageShown(_ screen: String) {
        startWatch?.cancel()
        onScreenViewed(screen)
    }

    private func pageAskedToClose() {
        onClose()
    }

    private func startFailed() {
        stopEngine()
        let errorPage = UIHostingController(
            rootView: CollectionStartErrorView(
                retry: { [weak self] in self?.retry() }, close: { [weak self] in self?.pageAskedToClose() }))
        self.errorPage = errorPage
        embed(errorPage)
    }

    func retry() {
        guard let errorPage else { return }
        remove(errorPage)
        self.errorPage = nil
        start()
    }

    private func stopEngine() {
        startWatch?.cancel()
        guard let engine else { return }
        engine.close()
        remove(engine)
        self.engine = nil
    }

    private func embed(_ child: UIViewController) {
        addChild(child)
        child.view.frame = view.bounds
        child.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(child.view)
        child.didMove(toParent: self)
    }

    private func remove(_ child: UIViewController) {
        child.willMove(toParent: nil)
        child.view.removeFromSuperview()
        child.removeFromParent()
    }
}
