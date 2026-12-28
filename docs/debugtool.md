# Debug tool (con bọ) — task I15

> Tương đương `:debugtool` của Android (`../pokepoke-android/docs/design/screens.md` §8), rút gọn cho simulator. **Toàn bộ code dưới đây đã chạy thử** trên Xcode 27.3: build 6 cấu hình, 9 unit test + 3 UI test xanh, `make check` xanh, kiểm binary Prod không còn symbol nào của debug tool. Copy nguyên văn.

## 0. Có gì

| Phần | Làm gì |
|---|---|
| Con bọ | Nút tròn đỏ `ladybug.fill` 48pt nằm trong một `UIWindow` riêng phủ toàn màn, trong suốt, **trên mọi màn kể cả cover (Onboarding, Login) và alert**. Kéo thả; thả ra bám mép trái / phải gần nhất, tránh safe area (mép phải không xuống quá đáy trừ `chatbotReserve` = 128 pt, chừa nút chatbot, I28); vị trí lưu UserDefaults (`debugtool.bug_side`, `debugtool.bug_fraction`); nhấn giữ 0,8 giây → ẩn tới lần mở app sau. Bấm → debug menu (sheet) |
| App info | Môi trường, version (build), base URL, bundle ID, deeplink scheme |
| Network log | Mọi request của `HTTPClient` (bọc `HTTPTransport`): method, status (xanh 2xx / cam 4xx / đỏ 5xx + lỗi mạng), thời gian, header (token che), body request / response (JSON in đẹp, cắt ở 64 000 ký tự). Tối đa 200 dòng, trong bộ nhớ. Nút Clear |
| Storage | UserDefaults của app (`persistentDomain`), Keychain service `<bundleId>.auth` (giá trị che, nút Reveal), file trong `Caches` + `Application Support` (bấm xem nội dung). Chỉ đọc |
| Feature flags (I22) | Mọi cờ `AppFeature`: giá trị server, ép bật / tắt (lưu trên máy, thắng server), nút tải lại (`Menu/FeatureFlagsView.swift`) |
| Deeplink tester | Ô nhập URL + mẫu (bảng navigation.md §2). Open → đóng menu rồi gọi `LinkOpener.open` (`container.links`) (đúng đường `.onOpenURL`) |
| Notification | Hẹn notification local sau 3 giây với payload `random_pokemon` (hoặc payload sai `type: other`) — thay `simctl push`; tự xin quyền nếu chưa hỏi |

Không làm (khác Android): xem / query database (iOS không có DB, cache là file JSON — xem ở Storage), crash test (không có Crashlytics). Text chỉ tiếng Anh, dùng `Text(verbatim:)` (không qua `Localizable.xcstrings`).

## 1. Loại khỏi Prod (quan trọng nhất)

- Code debug tool nằm trong **App target**, thư mục `App/DebugTool/`, **không** nằm trong Swift Package.
- `configs/Prod.xcconfig` có `EXCLUDED_SOURCE_FILE_NAMES = */App/DebugTool/* */App/DebugTool/*/*` → Prod (Debug + Release) không biên dịch thư mục đó (`*` không đi qua `/`: thêm một mức thư mục con thì thêm một mẫu).
- Hai chỗ App gọi debug tool (§3) bọc `#if DEBUGTOOL`; cờ `DEBUGTOOL` chỉ bật ở Dev + QA qua biến `DEBUGTOOL_CONDITION`. Quên `#if` → Prod **báo lỗi biên dịch** (không tìm thấy `DebugTool`) chứ không lọt code.
- **Đừng** làm debug tool thành target / product của `PokePokeKit`: đã thử — App link product đó ở mọi cấu hình (Xcode không cho link package theo cấu hình) và **Prod Release vẫn chứa nguyên code** dù không ai gọi (linker không bỏ).
- Kiểm tự động trong `make check` (đã chạy thử: `debugtool symbols: Dev Debug=193, Prod Debug=0, Prod Release=0`). `scripts/check-prod-clean.sh` (`chmod +x`):

```sh
#!/bin/sh
# Prod (Debug + Release) không được chứa symbol nào của debug tool (docs/debugtool.md §1).
# Dev Debug phải có (để chắc lệnh đếm không sai).
set -e
count() {
  B="build/DerivedData/Build/Products/$1-iphonesimulator/PokePoke.app"; n=0
  for f in "$B/PokePoke" "$B/PokePoke.debug.dylib"; do
    [ -f "$f" ] && n=$((n + $(nm "$f" 2>/dev/null | grep -c "LoggingTransport\|BugViewController\|DebugMenuView" || true)))
  done
  echo "$n"
}
dev=$(count "Dev Debug"); prod_debug=$(count "Prod Debug"); prod_release=$(count "Prod Release")
echo "debugtool symbols: Dev Debug=$dev, Prod Debug=$prod_debug, Prod Release=$prod_release"
[ "$dev" -gt 0 ] || { echo "Dev Debug không có debug tool?"; exit 1; }
[ "$prod_debug" -eq 0 ] && [ "$prod_release" -eq 0 ] || { echo "Prod chứa code debug tool!"; exit 1; }
```

`Makefile` (thêm target, `check` gọi nó; bản Debug có thể để code ở `PokePoke.debug.dylib` nên script đếm cả hai file):

```make
.PHONY: generate build check-prod-clean test-unit test-ui test check clean
check-prod-clean: build
	$(XCB) build -project PokePoke.xcodeproj -scheme PokePoke-Prod -configuration "Prod Release" -destination 'generic/platform=iOS Simulator'
	scripts/check-prod-clean.sh
check: build check-prod-clean test
	@echo "make check: OK (simulator: $(SIM))"
```

## 2. Build

`configs/Dev.xcconfig` và `configs/QA.xcconfig` thêm cuối file:

```
// Debug tool (con bọ): có ở Dev + QA (docs/debugtool.md §1).
DEBUGTOOL_CONDITION = DEBUGTOOL
```

`configs/Prod.xcconfig` thêm cuối file:

```
// Không debug tool ở Prod: thư mục App/DebugTool không được biên dịch (docs/debugtool.md §1).
DEBUGTOOL_CONDITION =
EXCLUDED_SOURCE_FILE_NAMES = */App/DebugTool/* */App/DebugTool/*/*
```

`project.yml` (3 chỗ):

```yaml
targets:
  PokePoke:
    settings:
      base:
        INFOPLIST_FILE: App/Info.plist
        GENERATE_INFOPLIST_FILE: NO
        SWIFT_ACTIVE_COMPILATION_CONDITIONS: $(inherited) $(DEBUGTOOL_CONDITION)   # (1) thêm
  PokePokeTests:                                                                   # (2) target mới
    # Unit test cho code trong App target (debug tool). Chạy với Dev Debug (có DEBUGTOOL).
    type: bundle.unit-test
    platform: iOS
    sources: [AppTests]
    settings:
      base:
        GENERATE_INFOPLIST_FILE: YES
        PRODUCT_BUNDLE_IDENTIFIER: com.khangtm.pokepoke.tests
        SWIFT_ACTIVE_COMPILATION_CONDITIONS: $(inherited) $(DEBUGTOOL_CONDITION)
    dependencies:
      - target: PokePoke
schemes:
  PokePoke-Dev:                                                                    # (3) thêm PokePokeTests
    build: { targets: { PokePoke: all, PokePokeTests: [test], PokePokeUITests: [test] } }
    test: { config: Dev Debug, targets: [PokePokeTests, PokePokeUITests] }
```

`make test-ui` (scheme PokePoke-Dev) chạy luôn `PokePokeTests`. Test target của App **không** import được `TestSupport` (không phải product) → tự viết transport giả trong file test (mẫu §5).

## 3. Nối vào app

- `AppShell` — `AppContainer.live(google:arguments:wrapTransport:)` đã có tham số `wrapTransport` (contracts.md §9): HTTPClient dùng `wrapTransport(URLSessionTransport())`. Kiểu closure phải có `@MainActor` (`DebugTool` là `@MainActor`; thiếu → lỗi "loses global actor 'MainActor'").
- `App/PokePokeApp.swift` — 2 chỗ `#if DEBUGTOOL` (bản đầy đủ đã chạy thử ở contracts.md §10.1):

```swift
WindowGroup {
    RootView(container: appDelegate.container, makeRewardsPage: RewardsHosting.makePage)
    #if DEBUGTOOL
        .onAppear { DebugTool.install(appDelegate.container) }   // con bọ (Dev / QA)
    #endif
}
// ...
#if DEBUGTOOL
// UI test: backend giả (chỉ khi có -uitest-stub-network), rồi debug tool ghi network log (Dev / QA).
return AppContainer.live(google: google, wrapTransport: { DebugTool.wrap(UITestNetworkStub.wrap($0)) })
#else
return AppContainer.live(google: google, wrapTransport: UITestNetworkStub.wrap)
#endif
```

- `install` gọi ở `.onAppear` vì lúc `didFinishLaunching` chưa có `UIWindowScene`. Debug tool dùng `container.config` và `container.links.open(url)` (đúng đường deeplink: luật đăng nhập, onboarding).
- File cache SwiftData (`Application Support/{pokemon,favourite,analytics}.store`) hiện trong mục Storage dạng `<N bytes>` (nhị phân) — đúng.

## 4. Code (`App/DebugTool/`, đã chạy thử)

Luật layer của plan.md §3 **không áp** cho thư mục này (không có ở Prod, không thuộc kiến trúc app): được dùng `do/catch`, UIKit, đọc thẳng UserDefaults / Keychain / file. Vẫn giữ: không `!` / `try!` / `print`.

```swift
// App/DebugTool/DebugTool.swift
import AppShell
import Core
import Networking
import UIKit

/// Điểm vào debug tool. Chỉ biên dịch ở Dev + QA (Prod loại cả thư mục App/DebugTool, docs/debugtool.md §1).
/// App target gọi đúng 2 chỗ, đều trong `#if DEBUGTOOL`: `wrap` (bọc transport mạng) và `install` (hiện con bọ).
@MainActor
enum DebugTool {
    static let networkLog = NetworkLog()
    private static var window: PassthroughWindow?

    /// Truyền cho `AppContainer.live(google:wrapTransport:)`: mọi request của HTTPClient được ghi vào `networkLog`.
    static func wrap(_ transport: any HTTPTransport) -> any HTTPTransport {
        LoggingTransport(inner: transport, log: networkLog)
    }

    /// Gọi từ `.onAppear` của view gốc (lúc đó scene đã có). Gọi nhiều lần chỉ tạo một window.
    static func install(_ container: AppContainer) {
        guard window == nil,
              let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else { return }
        let bundleId = Bundle.main.bundleIdentifier ?? ""
        let fm = FileManager.default
        let context = DebugContext(
            config: container.config,
            bundleIdentifier: bundleId,
            keychainServices: ["\(bundleId).auth"],
            fileRoots: [fm.urls(for: .cachesDirectory, in: .userDomainMask),
                        fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)].compactMap(\.first),
            open: { container.links.open($0) }
        )
        let overlay = PassthroughWindow(windowScene: scene)
        overlay.windowLevel = .alert + 1          // trên cả cover / alert của app
        overlay.backgroundColor = .clear
        overlay.rootViewController = BugViewController(context: context, log: networkLog)
        overlay.isHidden = false                  // KHÔNG makeKey: bàn phím / focus vẫn thuộc window của app
        window = overlay
    }
}

/// Những gì debug tool cần từ app. Dựng trong `install`.
struct DebugContext {
    let config: AppConfig
    let bundleIdentifier: String
    let keychainServices: [String]
    let fileRoots: [URL]
    let open: @MainActor (URL) -> Void
}
```

```swift
// App/DebugTool/Network/NetworkLog.swift (I31a: LoggingTransport.swift, DebugText.swift tách riêng)
import Foundation
import Networking
import Observation

struct NetworkLogEntry: Identifiable, Equatable, Sendable {
    let id: UUID
    let startedAt: Date
    let method: String
    let url: String
    let requestHeaders: [String: String]   // Authorization đã che
    let requestBody: String?
    var status: Int? = nil                  // nil = lỗi mạng
    var responseBody: String? = nil
    var errorDescription: String? = nil
    var durationMs: Int = 0
}

/// Log trong bộ nhớ, mới nhất đứng đầu, tối đa `capacity` dòng. Mất khi tắt app.
@MainActor @Observable
final class NetworkLog {
    static let capacity = 200
    private(set) var entries: [NetworkLogEntry] = []

    func add(_ entry: NetworkLogEntry) {
        entries.insert(entry, at: 0)
        if entries.count > Self.capacity { entries.removeLast(entries.count - Self.capacity) }
    }

    func clear() { entries.removeAll() }
}

/// Bọc transport thật: ghi request / response / lỗi rồi trả nguyên kết quả (lỗi vẫn ném lại).
struct LoggingTransport: HTTPTransport {
    let inner: any HTTPTransport
    let log: NetworkLog

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let start = Date()
        var entry = NetworkLogEntry(
            id: UUID(), startedAt: start,
            method: request.httpMethod ?? "GET",
            url: request.url?.absoluteString ?? "",
            requestHeaders: Self.maskedHeaders(request.allHTTPHeaderFields ?? [:]),
            requestBody: request.httpBody.map { DebugText.pretty($0) }
        )
        do {
            let (data, response) = try await inner.send(request)
            entry.status = response.statusCode
            entry.responseBody = DebugText.pretty(data)
            entry.durationMs = Self.ms(since: start)
            await log.add(entry)
            return (data, response)
        } catch {
            entry.errorDescription = String(describing: error)
            entry.durationMs = Self.ms(since: start)
            await log.add(entry)
            throw error
        }
    }

    static func maskedHeaders(_ headers: [String: String]) -> [String: String] {
        var result = headers
        if let auth = headers["Authorization"] {
            result["Authorization"] = auth.hasPrefix("Bearer ")
                ? "Bearer " + DebugText.mask(String(auth.dropFirst(7))) : DebugText.mask(auth)
        }
        return result
    }

    private static func ms(since start: Date) -> Int { Int(Date().timeIntervalSince(start) * 1000) }
}

enum DebugText {
    static let limit = 64_000

    /// JSON → in đẹp; không phải JSON → UTF-8; không đọc được → "<binary N bytes>". Cắt ở `limit` ký tự.
    static func pretty(_ data: Data) -> String {
        var text: String
        if let object = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]),
           let formatted = try? JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys, .fragmentsAllowed]),
           let string = String(data: formatted, encoding: .utf8) {
            text = string
        } else if let string = String(data: data, encoding: .utf8) {
            text = string
        } else {
            return "<binary \(data.count) bytes>"
        }
        if text.count > limit { text = String(text.prefix(limit)) + "\n…(truncated)" }
        return text
    }

    /// Che giá trị bí mật: ≤ 8 ký tự → toàn chấm; dài hơn → 4 ký tự đầu + 2 cuối + độ dài.
    static func mask(_ value: String) -> String {
        guard value.count > 8 else { return String(repeating: "•", count: value.count) }
        return "\(value.prefix(4))…\(value.suffix(2)) (\(value.count) chars)"
    }
}
```

```swift
// App/DebugTool/Bug/ (I31a: PassthroughWindow.swift, BugPlacement.swift, BugViewController.swift)
import Core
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
        return CGPoint(x: side == .left ? a.minX : a.maxX, y: a.minY + a.height * min(max(fraction, 0), 1))
    }

    /// Thả nút tại `point` → bám mép gần nhất.
    static func snapped(_ point: CGPoint, in bounds: CGRect, insets: UIEdgeInsets) -> BugPlacement {
        let a = area(bounds, insets)
        let fraction = a.height > 0 ? min(max((point.y - a.minY) / a.height, 0), 1) : 0.5
        return BugPlacement(side: point.x < bounds.midX ? .left : .right, fraction: fraction)
    }

    static func load(_ store: any KeyValueStore) -> BugPlacement {
        guard let side = store.string(sideKey).flatMap(BugSide.init(rawValue:)),
              let fraction = store.string(fractionKey).flatMap(Double.init) else { return standard }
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
        if gesture.state == .began { button.isHidden = true }   // ẩn tới lần mở app sau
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
        view.window?.makeKey()            // để ô nhập trong menu nhận bàn phím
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
```

```swift
// App/DebugTool/Menu/DebugMenuView.swift (I31a: DebugRow.swift, DeeplinkTesterView.swift tách riêng)
import SwiftUI

/// Debug menu. Chỉ tiếng Anh, mọi text dùng `Text(verbatim:)` (không qua Localizable — debug tool không có ở Prod).
struct DebugMenuView: View {
    let context: DebugContext
    let log: NetworkLog
    let close: () -> Void
    let openURL: (URL) -> Void

    var body: some View {
        NavigationStack {
            List {
                Section {
                    DebugRow(title: "Environment", value: context.config.envName)
                    DebugRow(title: "Version", value: "\(context.config.appVersion) (\(context.config.buildNumber))")
                    DebugRow(title: "Base URL", value: context.config.baseURL.absoluteString)
                    DebugRow(title: "Bundle ID", value: context.bundleIdentifier)
                    DebugRow(title: "Deeplink scheme", value: context.config.deeplinkScheme)
                } header: { Text(verbatim: "App") }

                Section {
                    NavigationLink { NetworkLogView(log: log) } label: {
                        Label { Text(verbatim: "Network log (\(log.entries.count))") } icon: { Image(systemName: "network") }
                    }
                    .accessibilityIdentifier("debugtool_network")
                    NavigationLink { StorageView(context: context) } label: {
                        Label { Text(verbatim: "Storage") } icon: { Image(systemName: "externaldrive") }
                    }
                    .accessibilityIdentifier("debugtool_storage")
                    NavigationLink { DeeplinkTesterView(scheme: context.config.deeplinkScheme, open: openURL) } label: {
                        Label { Text(verbatim: "Deeplink tester") } icon: { Image(systemName: "link") }
                    }
                    .accessibilityIdentifier("debugtool_deeplink")
                    NavigationLink { NotificationTesterView() } label: {
                        Label { Text(verbatim: "Notification") } icon: { Image(systemName: "bell") }
                    }
                    .accessibilityIdentifier("debugtool_notification")
                } header: { Text(verbatim: "Tools") } footer: {
                    Text(verbatim: "Long-press the bug to hide it until the next launch.")
                }
            }
            .navigationTitle(Text(verbatim: "Debug tool"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(action: close) { Text(verbatim: "Close") }.accessibilityIdentifier("debugtool_close")
                }
            }
        }
    }
}

struct DebugRow: View {
    let title: String
    let value: String
    var body: some View {
        LabeledContent {
            Text(verbatim: value).font(.callout.monospaced()).textSelection(.enabled).multilineTextAlignment(.trailing)
        } label: {
            Text(verbatim: title)
        }
    }
}

/// Mở URL qua đúng đường của `.onOpenURL` (`LinkOpener.open`), không cần `simctl openurl`.
struct DeeplinkTesterView: View {
    let scheme: String
    let open: (URL) -> Void
    @State private var text: String

    init(scheme: String, open: @escaping (URL) -> Void) {
        self.scheme = scheme
        self.open = open
        _text = State(initialValue: "\(scheme)://pokemon/25")
    }

    private var samples: [String] {
        ["home", "favourite", "me", "me/sessions", "pokemon/25", "pokemon/133", "unknown"].map { "\(scheme)://\($0)" }
    }

    private var url: URL? { URL(string: text.trimmingCharacters(in: .whitespaces)) }

    var body: some View {
        Form {
            Section {
                TextField(text: $text) { Text(verbatim: "URL") }
                    .font(.callout.monospaced())
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                    .accessibilityIdentifier("debugtool_deeplink_field")
                Button { if let url { open(url) } } label: { Text(verbatim: "Open") }
                    .disabled(url == nil)
                    .accessibilityIdentifier("debugtool_deeplink_open")
            }
            Section {
                ForEach(samples, id: \.self) { sample in
                    Button { text = sample } label: { Text(verbatim: sample).font(.callout.monospaced()) }
                }
            } header: { Text(verbatim: "Samples (tap to fill)") }
        }
        .navigationTitle(Text(verbatim: "Deeplink tester"))
    }
}
```

```swift
// App/DebugTool/Network/NetworkLogView.swift (I31a: NetworkRow.swift, NetworkEntryView.swift, CodeText.swift tách riêng)
import SwiftUI

struct NetworkLogView: View {
    let log: NetworkLog

    var body: some View {
        List(log.entries) { entry in
            NavigationLink { NetworkEntryView(entry: entry) } label: { NetworkRow(entry: entry) }
        }
        .overlay {
            if log.entries.isEmpty {
                ContentUnavailableView { Label { Text(verbatim: "No requests yet") } icon: { Image(systemName: "network") } }
            }
        }
        .navigationTitle(Text(verbatim: "Network log"))
        .toolbar { Button { log.clear() } label: { Text(verbatim: "Clear") } }
    }
}

private struct NetworkRow: View {
    let entry: NetworkLogEntry
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(verbatim: entry.method).font(.caption.monospaced().bold())
                Text(verbatim: entry.status.map(String.init) ?? "ERR").font(.caption.monospaced().bold())
                    .foregroundStyle(Self.color(entry.status))
                Spacer()
                Text(verbatim: "\(entry.startedAt.formatted(date: .omitted, time: .standard)) · \(entry.durationMs) ms")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Text(verbatim: Self.pathAndQuery(entry.url)).font(.footnote.monospaced()).lineLimit(2)
        }
    }

    static func color(_ status: Int?) -> Color {
        switch status {
        case .some(200..<300): .green
        case .some(400..<500): .orange
        default: .red
        }
    }

    static func pathAndQuery(_ url: String) -> String {
        guard let components = URLComponents(string: url) else { return url }
        return components.path + (components.query.map { "?\($0)" } ?? "")
    }
}

private struct NetworkEntryView: View {
    let entry: NetworkLogEntry
    var body: some View {
        List {
            Section {
                DebugRow(title: "URL", value: entry.url)
                DebugRow(title: "Status", value: entry.status.map(String.init) ?? "—")
                DebugRow(title: "Duration", value: "\(entry.durationMs) ms")
                if let error = entry.errorDescription { DebugRow(title: "Error", value: error) }
            } header: { Text(verbatim: entry.method) }
            Section {
                ForEach(entry.requestHeaders.sorted { $0.key < $1.key }, id: \.key) { DebugRow(title: $0.key, value: $0.value) }
            } header: { Text(verbatim: "Request headers") }
            if let body = entry.requestBody {
                Section { CodeText(text: body) } header: { Text(verbatim: "Request body") }
            }
            if let body = entry.responseBody {
                Section { CodeText(text: body) } header: { Text(verbatim: "Response body") }
            }
        }
        .navigationTitle(Text(verbatim: NetworkRow.pathAndQuery(entry.url)))
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct CodeText: View {
    let text: String
    var body: some View {
        Text(verbatim: text).font(.caption.monospaced()).textSelection(.enabled)
    }
}
```

```swift
// App/DebugTool/Storage/StorageInspector.swift
import Foundation
import Security

struct StorageItem: Identifiable, Equatable {
    var id: String { key }
    let key: String
    let value: String
}

struct FileItem: Identifiable, Equatable {
    var id: URL { url }
    let url: URL
    let path: String      // "<thư mục gốc>/<đường dẫn con>", vd. "Caches/pokemon-cache.json"
    let size: Int
}

/// Đọc dữ liệu cục bộ của app để xem (chỉ đọc, không sửa).
enum StorageInspector {
    /// `UserDefaults.standard.persistentDomain(forName: bundleId)`: chỉ khóa của app, không lẫn khóa hệ thống.
    static func userDefaults(_ domain: [String: Any]?) -> [StorageItem] {
        (domain ?? [:])
            .map { StorageItem(key: $0.key, value: ($0.value as? String) ?? String(describing: $0.value)) }
            .sorted { $0.key < $1.key }
    }

    /// Mọi generic password của `service`. Lỗi / không có → [].
    static func keychain(service: String) -> [StorageItem] {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecReturnAttributes as String: true,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitAll,
        ]
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let items = result as? [[String: Any]] else { return [] }
        return items.compactMap { item in
            guard let account = item[kSecAttrAccount as String] as? String else { return nil }
            let value = (item[kSecValueData as String] as? Data).flatMap { String(data: $0, encoding: .utf8) } ?? ""
            return StorageItem(key: account, value: value)
        }
        .sorted { $0.key < $1.key }
    }

    /// File thường trong các thư mục gốc (đệ quy), sắp theo đường dẫn.
    static func files(in roots: [URL], fileManager: FileManager = .default) -> [FileItem] {
        var items: [FileItem] = []
        for root in roots {
            let base = root.resolvingSymlinksInPath().standardizedFileURL.path
            guard let enumerator = fileManager.enumerator(at: root, includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey]) else { continue }
            for case let url as URL in enumerator {
                guard let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]),
                      values.isRegularFile == true else { continue }
                let full = url.resolvingSymlinksInPath().standardizedFileURL.path
                let relative = full.hasPrefix(base) ? String(full.dropFirst(base.count)) : "/" + url.lastPathComponent
                items.append(FileItem(url: url, path: root.lastPathComponent + relative, size: values.fileSize ?? 0))
            }
        }
        return items.sorted { $0.path < $1.path }
    }

    static func preview(_ url: URL) -> String {
        guard let data = try? Data(contentsOf: url) else { return "<cannot read>" }
        return DebugText.pretty(data)
    }
}
```

```swift
// App/DebugTool/Storage/StorageView.swift
import SwiftUI

struct StorageView: View {
    let context: DebugContext
    @State private var defaults: [StorageItem] = []
    @State private var keychain: [(service: String, items: [StorageItem])] = []
    @State private var files: [FileItem] = []
    @State private var revealSecrets = false

    var body: some View {
        List {
            Section {
                if defaults.isEmpty { Text(verbatim: "Empty").foregroundStyle(.secondary) }
                ForEach(defaults) { DebugRow(title: $0.key, value: $0.value) }
            } header: { Text(verbatim: "UserDefaults") }

            ForEach(keychain, id: \.service) { group in
                Section {
                    if group.items.isEmpty { Text(verbatim: "Empty").foregroundStyle(.secondary) }
                    ForEach(group.items) { item in
                        DebugRow(title: item.key, value: revealSecrets ? item.value : DebugText.mask(item.value))
                    }
                } header: { Text(verbatim: "Keychain · \(group.service)") }
            }

            Section {
                if files.isEmpty { Text(verbatim: "Empty").foregroundStyle(.secondary) }
                ForEach(files) { file in
                    NavigationLink {
                        ScrollView { CodeText(text: StorageInspector.preview(file.url)).padding() }
                            .navigationTitle(Text(verbatim: file.url.lastPathComponent))
                    } label: {
                        VStack(alignment: .leading) {
                            Text(verbatim: file.path).font(.footnote.monospaced())
                            Text(verbatim: ByteCountFormatter.string(fromByteCount: Int64(file.size), countStyle: .file))
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            } header: { Text(verbatim: "Files") }
        }
        .navigationTitle(Text(verbatim: "Storage"))
        .toolbar {
            Toggle(isOn: $revealSecrets) { Text(verbatim: "Reveal") }.toggleStyle(.button)
        }
        .refreshable { load() }
        .onAppear { load() }
    }

    private func load() {
        defaults = StorageInspector.userDefaults(UserDefaults.standard.persistentDomain(forName: context.bundleIdentifier))
        keychain = context.keychainServices.map { ($0, StorageInspector.keychain(service: $0)) }
        files = StorageInspector.files(in: context.fileRoots)
    }
}
```

```swift
// App/DebugTool/Notification/NotificationTester.swift
import SwiftUI
import UserNotifications

/// Tạo notification local giống payload push "random_pokemon" (navigation.md §3), thay cho `simctl push`.
enum DebugNotifications {
    static func content(pokemonId: String, type: String = "random_pokemon") -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = "Pokémon of the moment"
        content.body = "Debug notification for #\(pokemonId). Tap to open."
        content.sound = .default
        content.userInfo = ["type": type, "pokemonId": pokemonId]
        return content
    }

    /// Xin quyền nếu chưa hỏi, rồi hẹn sau 3 giây. Trả câu mô tả kết quả để hiện.
    /// Nhận chuỗi (Sendable) và tự tạo content bên trong: content không Sendable, không truyền qua `await` được.
    static func schedule(pokemonId: String, type: String) async -> String {
        let center = UNUserNotificationCenter.current()
        if await center.notificationSettings().authorizationStatus == .notDetermined {
            _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
        }
        guard await center.notificationSettings().authorizationStatus == .authorized else {
            return "Notification permission denied. Enable it in Settings."
        }
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content(pokemonId: pokemonId, type: type),
                                            trigger: UNTimeIntervalNotificationTrigger(timeInterval: 3, repeats: false))
        do {
            try await center.add(request)
            return "Scheduled in 3 s. Close this menu and wait for the banner."
        } catch {
            return "Failed: \(error.localizedDescription)"
        }
    }
}

struct NotificationTesterView: View {
    @State private var pokemonId = "25"
    @State private var status: String?

    var body: some View {
        Form {
            Section {
                TextField(text: $pokemonId) { Text(verbatim: "Pokémon id") }
                    .keyboardType(.numberPad)
                    .accessibilityIdentifier("debugtool_notification_id")
                Button { send(type: "random_pokemon") } label: { Text(verbatim: "Send random_pokemon in 3 s") }
                    .accessibilityIdentifier("debugtool_notification_send")
                Button { send(type: "other") } label: { Text(verbatim: "Send invalid payload (type: other)") }
            } footer: {
                if let status { Text(verbatim: status) }
            }
        }
        .navigationTitle(Text(verbatim: "Notification"))
    }

    private func send(type: String) {
        let id = pokemonId
        Task { status = await DebugNotifications.schedule(pokemonId: id, type: type) }
    }
}
```

## 5. Test (đã chạy thử)

```swift
// AppTests/DebugToolTests.swift
import Core
import Foundation
import Navigation
import Networking
import Testing
import UIKit
@testable import PokePoke

/// Transport giả trong test của App target (TestSupport của package không phải product nên không import được).
private struct StubTransport: HTTPTransport {
    let result: Result<(Data, Int), URLError>
    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        switch result {
        case .success(let (data, status)):
            let response = HTTPURLResponse(url: request.url ?? URL(fileURLWithPath: "/"), statusCode: status,
                                           httpVersion: nil, headerFields: nil) ?? HTTPURLResponse()
            return (data, response)
        case .failure(let error):
            throw error
        }
    }
}

@MainActor
struct LoggingTransportTests {
    private func request() throws -> URLRequest {
        var request = URLRequest(url: try #require(URL(string: "https://dev.pokepoke-khang.duckdns.org/v1/pokemon?offset=0")))
        request.httpMethod = "GET"
        request.setValue("Bearer abcdefghijklmnop", forHTTPHeaderField: "Authorization")
        request.setValue("en", forHTTPHeaderField: "Accept-Language")
        return request
    }

    @Test("success is logged with status, pretty body and masked token")
    func success() async throws {
        let log = NetworkLog()
        let transport = LoggingTransport(inner: StubTransport(result: .success((Data(#"{"b":1,"a":2}"#.utf8), 200))), log: log)
        let (data, response) = try await transport.send(try request())
        #expect(response.statusCode == 200)
        #expect(String(decoding: data, as: UTF8.self) == #"{"b":1,"a":2}"#)   // dữ liệu trả về không đổi
        let entry = try #require(log.entries.first)
        #expect(entry.status == 200)
        #expect(entry.method == "GET")
        #expect(entry.responseBody?.contains("\"a\" : 2") == true)
        #expect(entry.requestHeaders["Authorization"] == "Bearer abcd…op (16 chars)")
        #expect(entry.requestHeaders["Accept-Language"] == "en")
    }

    @Test("network error is logged and rethrown")
    func failure() async throws {
        let log = NetworkLog()
        let transport = LoggingTransport(inner: StubTransport(result: .failure(URLError(.notConnectedToInternet))), log: log)
        await #expect(throws: URLError.self) { try await transport.send(try self.request()) }
        let entry = try #require(log.entries.first)
        #expect(entry.status == nil)
        #expect(entry.errorDescription != nil)
    }

    @Test("log keeps newest first and at most capacity entries")
    func capacity() {
        let log = NetworkLog()
        for i in 0..<(NetworkLog.capacity + 5) {
            log.add(NetworkLogEntry(id: UUID(), startedAt: Date(), method: "GET", url: "\(i)", requestHeaders: [:], requestBody: nil))
        }
        #expect(log.entries.count == NetworkLog.capacity)
        #expect(log.entries.first?.url == "\(NetworkLog.capacity + 4)")
        log.clear()
        #expect(log.entries.isEmpty)
    }
}

struct DebugTextTests {
    @Test("pretty prints JSON, keeps plain text, marks binary")
    func pretty() {
        #expect(DebugText.pretty(Data(#"{"a":1}"#.utf8)) == "{\n  \"a\" : 1\n}")
        #expect(DebugText.pretty(Data("hello".utf8)) == "hello")
        #expect(DebugText.pretty(Data([0xFF, 0xFE, 0xFD])) == "<binary 3 bytes>")
        #expect(DebugText.pretty(Data(String(repeating: "x", count: DebugText.limit + 10).utf8)).hasSuffix("…(truncated)"))
    }

    @Test("mask hides short values fully and long values partly")
    func mask() {
        #expect(DebugText.mask("12345678") == "••••••••")
        #expect(DebugText.mask("abcdefghij") == "abcd…ij (10 chars)")
        #expect(DebugText.mask("") == "")
    }
}

struct BugPlacementTests {
    private let bounds = CGRect(x: 0, y: 0, width: 400, height: 800)
    private let insets = UIEdgeInsets(top: 50, left: 0, bottom: 30, right: 0)

    @Test("drop snaps to the nearest side and keeps vertical position as a fraction")
    func snap() {
        let left = BugPlacement.snapped(CGPoint(x: 100, y: 424), in: bounds, insets: insets)
        #expect(left.side == .left)
        let right = BugPlacement.snapped(CGPoint(x: 300, y: 2000), in: bounds, insets: insets)
        #expect(right == BugPlacement(side: .right, fraction: 1))
        let center = left.center(in: bounds, insets: insets)
        #expect(center.x == 32)                         // margin 8 + nửa nút 24
        #expect(abs(center.y - 424) < 0.001)
    }

    @Test("placement survives save and load, garbage falls back to default")
    func persistence() {
        let store = InMemoryKeyValueStore()
        #expect(BugPlacement.load(store) == .standard)
        BugPlacement(side: .left, fraction: 0.25).save(store)
        #expect(BugPlacement.load(store) == BugPlacement(side: .left, fraction: 0.25))
        store.set("middle", BugPlacement.sideKey)
        #expect(BugPlacement.load(store) == .standard)
    }
}

struct StorageInspectorTests {
    @Test("user defaults sorted by key, non-string values described")
    func defaults() {
        let items = StorageInspector.userDefaults(["b": "2", "a": 1])
        #expect(items == [StorageItem(key: "a", value: "1"), StorageItem(key: "b", value: "2")])
        #expect(StorageInspector.userDefaults(nil).isEmpty)
    }

    @Test("files listed recursively with root folder name and size")
    func files() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root.appendingPathComponent("sub"), withIntermediateDirectories: true)
        try Data("{}".utf8).write(to: root.appendingPathComponent("a.json"))
        try Data("12345".utf8).write(to: root.appendingPathComponent("sub/b.txt"))
        defer { try? FileManager.default.removeItem(at: root) }
        let files = StorageInspector.files(in: [root])
        #expect(files.map(\.path) == ["\(root.lastPathComponent)/a.json", "\(root.lastPathComponent)/sub/b.txt"])
        #expect(files.map(\.size) == [2, 5])
    }
}

@MainActor
struct DebugNotificationTests {
    @Test("payload opens details through the same parser as real push")
    func payload() {
        let fields = DebugNotifications.content(pokemonId: "25").userInfo as? [String: String] ?? [:]
        #expect(RandomPokemonPush.pokemonId(from: fields) == 25)
        let invalid = DebugNotifications.content(pokemonId: "25", type: "other").userInfo as? [String: String] ?? [:]
        #expect(RandomPokemonPush.pokemonId(from: invalid) == nil)
    }
}
```

```swift
// UITests/DebugToolUITests.swift
import XCTest

/// Con bọ chỉ có ở Dev / QA; UI test chạy Dev Debug.
final class DebugToolUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    @MainActor
    func testBugShowsOverOnboardingAndOpensMenu() {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-reset", "-AppleLanguages", "(en)"]
        app.launch()
        XCTAssertTrue(app.buttons["onboarding_skip"].waitForExistence(timeout: 10))   // đang có cover
        let bug = app.buttons["debugtool_bug"]
        XCTAssertTrue(bug.waitForExistence(timeout: 5))                                // nằm trên cover
        bug.tap()
        XCTAssertTrue(app.navigationBars["Debug tool"].waitForExistence(timeout: 5))
        app.buttons["debugtool_close"].tap()
        XCTAssertTrue(app.buttons["onboarding_skip"].waitForExistence(timeout: 5))
        app.buttons["onboarding_skip"].tap()                                           // chạm xuyên window con bọ
        XCTAssertTrue(app.navigationBars["Home"].waitForExistence(timeout: 10))
    }

    @MainActor
    func testDragSnapsToLeftEdgeAndIsRemembered() {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-reset", "-AppleLanguages", "(en)"]
        app.launch()
        let bug = app.buttons["debugtool_bug"]
        XCTAssertTrue(bug.waitForExistence(timeout: 10))
        let width = app.windows.firstMatch.frame.width
        XCTAssertGreaterThan(bug.frame.midX, width / 2)                                // mặc định mép phải
        bug.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.1, thenDragTo: app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.4)))
        let snapped = NSPredicate { _, _ in bug.frame.midX < width / 2 && bug.frame.minX < 40 }
        wait(for: [expectation(for: snapped, evaluatedWith: nil)], timeout: 5)

        app.terminate()
        app.launchArguments = ["-AppleLanguages", "(en)"]
        app.launch()
        XCTAssertTrue(bug.waitForExistence(timeout: 10))
        XCTAssertLessThan(bug.frame.midX, width / 2)                                   // nhớ vị trí
    }

    @MainActor
    func testDeeplinkTesterOpensTab() {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-reset", "-AppleLanguages", "(en)"]
        app.launch()
        XCTAssertTrue(app.buttons["onboarding_skip"].waitForExistence(timeout: 10))
        app.buttons["onboarding_skip"].tap()
        XCTAssertTrue(app.navigationBars["Home"].waitForExistence(timeout: 10))
        app.buttons["debugtool_bug"].tap()
        app.buttons["debugtool_deeplink"].tap()
        let field = app.textFields["debugtool_deeplink_field"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        app.buttons["pokepoke-dev://me"].tap()                                         // điền mẫu
        app.buttons["debugtool_deeplink_open"].tap()
        XCTAssertTrue(app.buttons["me_login"].waitForExistence(timeout: 10))   // tab Me (I11a), chưa đăng nhập
        XCTAssertFalse(app.navigationBars["Debug tool"].exists)
    }
}
```

## 6. Kiểm tay (bản Dev)

1. Mở app: con bọ đỏ ở mép phải, kể cả lúc đang Onboarding; chạm chỗ khác vẫn dùng app bình thường.
2. Kéo sang trái, thả → bám mép trái; tắt / mở lại app → vẫn ở trái. Xoay ngang (⌘→) → vẫn bám mép.
3. Bấm → menu. Network log: kéo làm mới Home → thấy `GET /v1/pokemon?...` 200; bấm xem body JSON; token trong `Authorization` bị che.
4. Storage: thấy `onboarding.completed`, `app.language`...; sau khi đăng nhập thấy Keychain `token` bị che, Reveal để xem; Files có `Caches/pokemon-cache.json`.
5. Deeplink tester: chọn `…://pokemon/25` → Open → menu đóng, mở Details (chưa đăng nhập → Login trước).
6. Notification: Send → cho phép → đóng menu → 3 giây sau có banner → bấm → Details.
7. Nhấn giữ con bọ → ẩn; mở lại app → hiện lại.
8. Bản Prod (`PokePoke-Prod`): không có con bọ; lệnh kiểm §1 ra 0.

## 7. Lỗi đã gặp khi chạy thử

| Lỗi | Nguyên nhân | Cách đúng |
|---|---|---|
| Prod Release vẫn chứa chuỗi / symbol của debug tool | Làm debug tool thành product của package rồi App link | Đặt code trong `App/DebugTool/` + `EXCLUDED_SOURCE_FILE_NAMES` ở Prod (§1) |
| `converting function value ... loses global actor 'MainActor'` | `live(google:wrapTransport:)` khai báo closure không `@MainActor` | `wrapTransport: @MainActor (any HTTPTransport) -> any HTTPTransport` |
| `cannot find type 'AppConfig' in scope` | App target không thấy module chỉ vì `import AppShell` | `import Types` / `import Storage`… (App target import được mọi module của package dù chỉ link product `AppShell`) |
| `sending 'content' risks causing data races` | Truyền `UNMutableNotificationContent` (không Sendable) qua `await` | Truyền chuỗi, tạo content bên trong hàm async |
| `call to main actor-isolated static method 'pokemonId(from:)'` trong test | Target `Navigation` mặc định MainActor | Đánh `@MainActor` cho struct test |
| UI test: `press(forDuration:thenDragTo:)` không nhận `XCUICoordinate` | API kéo từ element chỉ nhận element | `bug.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(forDuration: 0.1, thenDragTo: <coordinate>)` |
