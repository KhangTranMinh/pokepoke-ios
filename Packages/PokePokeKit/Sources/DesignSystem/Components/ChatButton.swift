import Localization
import SwiftUI

/// Nút nổi mở chat (AppShell đặt ở màn gốc của tab).
public struct ChatButton: View {
    let action: () -> Void
    @Environment(\.pokeTheme) private var theme

    public init(action: @escaping () -> Void) { self.action = action }

    public var body: some View {
        Button(action: action) {
            PokeIconView(.chatbot, size: 30)  // nút cỡ cố định
                .foregroundStyle(theme.onPrimary)
                .frame(width: 56, height: 56)
                .background(theme.primary, in: Circle())
                .shadow(color: .black.opacity(0.25), radius: 4, y: 2)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L10n.string("chat_open_button"))
        .accessibilityShowsLargeContentViewer {
            Label {
                Text(L10n.string("chat_title"))
            } icon: {
                PokeIconView(.chatbot, size: 64)
            }
        }
        .accessibilityIdentifier("chat_button")
    }
}
