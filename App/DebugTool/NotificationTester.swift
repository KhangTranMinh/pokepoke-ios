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

    /// Xin quyền (qua `askPermission` của app, chỉ khi chưa hỏi), rồi hẹn sau 3 giây. Trả câu mô tả kết quả để hiện.
    /// Nhận chuỗi (Sendable) và tự tạo content bên trong: content không Sendable, không truyền qua `await` được.
    static func schedule(pokemonId: String, type: String, askPermission: @MainActor () async -> Void) async -> String {
        let center = UNUserNotificationCenter.current()
        if await center.notificationSettings().authorizationStatus == .notDetermined {
            await askPermission()
        }
        guard await center.notificationSettings().authorizationStatus == .authorized else {
            return "Notification permission denied. Enable it in Settings."
        }
        let request = UNNotificationRequest(
            identifier: UUID().uuidString, content: content(pokemonId: pokemonId, type: type),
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
    let askPermission: @MainActor () async -> Void
    @State private var pokemonId = "25"
    @State private var status: String?

    var body: some View {
        Form {
            Section {
                TextField(text: $pokemonId) { Text(verbatim: "Pokémon id") }
                    .keyboardType(.numberPad)
                    .accessibilityIdentifier("debugtool_notification_id")
                Button {
                    send(type: "random_pokemon")
                } label: {
                    Text(verbatim: "Send random_pokemon in 3 s")
                }
                .accessibilityIdentifier("debugtool_notification_send")
                Button {
                    send(type: "other")
                } label: {
                    Text(verbatim: "Send invalid payload (type: other)")
                }
            } footer: {
                if let status { Text(verbatim: status) }
            }
        }
        .navigationTitle(Text(verbatim: "Notification"))
    }

    private func send(type: String) {
        let id = pokemonId
        let ask = askPermission
        Task { status = await DebugNotifications.schedule(pokemonId: id, type: type, askPermission: ask) }
    }
}
