import AppShell
import SwiftUI
import Types
import UserNotifications

@main
struct PokePokeApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup {
            // RootView.onOpenURL → LinkOpener.open (Google trước, rồi deeplink)
            RootView(
                container: appDelegate.container, makeRewardsPage: RewardsHosting.makePage,
                makeCollectionPage: CollectionHosting.makePage
            )
            #if DEBUGTOOL
                .onAppear { DebugTool.install(appDelegate.container) }  // con bọ (Dev / QA)
            #endif
        }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    let container: AppContainer = {
        let config = AppConfig.fromInfoPlist()
        let google = GoogleSignInTokenSource(clientID: config.googleIOSClientID, serverClientID: config.googleServerClientID)
        #if DEBUGTOOL
            // UI test: backend giả (chỉ khi có -uitest-stub-network), rồi debug tool ghi network log (Dev / QA).
            return AppContainer.live(google: google, wrapTransport: { DebugTool.wrap(UITestNetworkStub.wrap($0)) })
        #else
            return AppContainer.live(google: google, wrapTransport: UITestNetworkStub.wrap)
        #endif
    }()

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self  // phải đặt trước khi hàm này return (bấm notification lúc app tắt)
        return true
    }

    // Dùng bản completion handler, không dùng bản `async`: bản `nonisolated async` để Swift gọi completion
    // từ thread nền → UIKit crash "Call must be made on main thread" khi bấm banner (I13, đã gặp).

    /// App đang mở vẫn hiện banner.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list, .sound])
    }

    /// Bấm notification. userInfo không Sendable → lọc ra [String: String] rồi mới sang MainActor.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        var fields: [String: String] = [:]
        for (key, value) in response.notification.request.content.userInfo {
            if let key = key as? String, let value = value as? String { fields[key] = value }
        }
        Task { @MainActor in self.container.links.openNotification(fields) }
        completionHandler()
    }
}
