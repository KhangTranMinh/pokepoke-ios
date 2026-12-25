import FeatureChat
import SwiftUI

extension View {
    func chatButton(isVisible: Bool, inset: Bool = true, action: @escaping () -> Void) -> some View {
        modifier(ChatButtonPlacement(isVisible: isVisible, inset: inset, action: action))
    }
}

/// Góc dưới phải, ẩn khi bàn phím mở. `inset`: chừa chỗ cuối danh sách để nút không che nội dung.
struct ChatButtonPlacement: ViewModifier {
    let isVisible: Bool
    let inset: Bool
    let action: () -> Void
    @State private var isKeyboardShown = false

    func body(content: Content) -> some View {
        Group {
            if inset {
                content.safeAreaInset(edge: .bottom, alignment: .trailing, spacing: 0) { button }
            } else {
                content.overlay(alignment: .bottomTrailing) { button }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
            isKeyboardShown = true
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            isKeyboardShown = false
        }
    }

    @ViewBuilder private var button: some View {
        if isVisible && !isKeyboardShown {
            ChatButton(action: action).padding(.trailing, 16).padding(.vertical, 8)
        }
    }
}
