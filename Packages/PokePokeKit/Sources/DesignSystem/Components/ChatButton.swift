import Localization
import SwiftUI

/// Nút nổi mở chat (AppShell đặt ở màn gốc của tab).
public struct ChatButton: View {
    let action: () -> Void
    @Environment(\.pokeTheme) private var theme

    public init(action: @escaping () -> Void) { self.action = action }

    public var body: some View {
        Button(action: action) {
            Image(systemName: "bubble.left.and.bubble.right.fill")
                .font(.system(size: 22))  // nút cỡ cố định
                .foregroundStyle(theme.onPrimary)
                .frame(width: 56, height: 56)
                .background(theme.primary, in: Circle())
                .shadow(color: .black.opacity(0.25), radius: 4, y: 2)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L10n.string("chat_open_button"))
        .accessibilityShowsLargeContentViewer {
            Label(L10n.string("chat_title"), systemImage: "bubble.left.and.bubble.right.fill")
        }
        .accessibilityIdentifier("chat_button")
    }
}
