import AppCommon
import AppShell
import AppState
import Core
import Localization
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
            let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first
        else { return }
        let bundleId = Bundle.main.bundleIdentifier ?? ""
        let fm = FileManager.default
        let context = DebugContext(
            config: container.config,
            featureFlags: container.featureFlags,
            bundleIdentifier: bundleId,
            keychainServices: ["\(bundleId).auth"],
            fileRoots: [
                fm.urls(for: .cachesDirectory, in: .userDomainMask),
                fm.urls(for: .applicationSupportDirectory, in: .userDomainMask),
            ].compactMap(\.first),
            open: { container.open($0) },
            askNotificationPermission: {
                guard !container.settings.notificationPermissionAsked else { return }
                container.settings.notificationPermissionAsked = true  // đặt trước await, như AppContainer (I13)
                await container.notificationPermission.request()
            }
        )
        let overlay = PassthroughWindow(windowScene: scene)
        overlay.windowLevel = .alert + 1  // trên cả cover / alert của app
        overlay.backgroundColor = .clear
        overlay.rootViewController = BugViewController(context: context, log: networkLog)
        overlay.isHidden = false  // KHÔNG makeKey: bàn phím / focus vẫn thuộc window của app
        window = overlay
    }
}

/// Những gì debug tool cần từ app. Dựng trong `install`.
struct DebugContext {
    let config: AppConfig
    let featureFlags: FeatureFlagsStore
    let bundleIdentifier: String
    let keychainServices: [String]
    let fileRoots: [URL]
    let open: @MainActor (URL) -> Void
    /// Xin quyền notification đúng đường của app (cờ `notificationPermissionAsked` + `NotificationPermission`), không hỏi hai lần.
    let askNotificationPermission: @MainActor () async -> Void
}
