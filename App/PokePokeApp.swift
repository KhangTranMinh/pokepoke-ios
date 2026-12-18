import AppShell
import Core
import SwiftUI
import UserNotifications

@main
struct PokePokeApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup {
            RootView(container: appDelegate.container)     // RootView.onOpenURL → AppContainer.open (Google trước, rồi deeplink)
            #if DEBUGTOOL
                .onAppear { DebugTool.install(appDelegate.container) }   // con bọ (Dev / QA)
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

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self   // phải đặt trước khi hàm này return (bấm notification lúc app tắt)
        return true
    }

    /// App đang mở vẫn hiện banner.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    /// Bấm notification. userInfo không Sendable → lọc ra [String: String] trước khi sang MainActor.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            didReceive response: UNNotificationResponse) async {
        var fields: [String: String] = [:]
        for (key, value) in response.notification.request.content.userInfo {
            if let key = key as? String, let value = value as? String { fields[key] = value }
        }
        await MainActor.run { container.openNotification(fields) }
    }
}
