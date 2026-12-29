import DesignSystem
import UIKit

public final class EmbeddedPageController: UIViewController {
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

    public override func viewDidLoad() {
        super.viewDidLoad()
        let child = page.controller
        addChild(child)
        child.view.frame = view.bounds
        child.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(child.view)
        child.didMove(toParent: self)
    }

    /// Vuốt cạnh sẽ gỡ cả trang từ màn trong (giỏ, đang gửi đơn): tắt, dùng nút của trang.
    public override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard let navigationController else { return }
        var gestures = [navigationController.interactivePopGestureRecognizer]
        if #available(iOS 26, *) { gestures.append(navigationController.interactiveContentPopGestureRecognizer) }
        disabledGestures = gestures.compactMap { $0 }.filter(\.isEnabled)
        for gesture in disabledGestures { gesture.isEnabled = false }
    }

    public override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        for gesture in disabledGestures { gesture.isEnabled = true }
        disabledGestures = []
    }

    func apply(theme: PokeTheme) {
        if !isClosed { page.apply(theme) }
    }

    func close() {
        guard !isClosed else { return }
        isClosed = true
        page.close()
        closed()
    }
}
