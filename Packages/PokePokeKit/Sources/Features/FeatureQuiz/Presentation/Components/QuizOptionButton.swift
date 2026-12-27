import DesignSystem
import Localization
import SwiftUI

/// Đúng / sai phân biệt bằng icon, viền và chữ VoiceOver, không chỉ bằng màu.
struct QuizOptionButton: View {
    enum Look: Equatable {
        case normal, disabled, selected, sending, correct, wrong
    }

    let title: String
    let look: Look
    let action: () -> Void
    @Environment(\.pokeTheme) private var theme

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                icon
                Text(verbatim: title)
                    .font(.headline)
                    .strikethrough(look == .wrong)
                    .multilineTextAlignment(.center)
            }
            .foregroundStyle(look == .disabled || look == .wrong ? Color.secondary : Color.primary)
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 56, maxHeight: .infinity)
            // background sau nằm dưới: màu trạng thái phủ lên nền thẻ.
            .background(tint?.opacity(0.15) ?? .clear, in: shape)
            .background(Color(.secondarySystemGroupedBackground), in: shape)
            .overlay(shape.strokeBorder(tint ?? Color(.separator), lineWidth: tint == nil ? 1 : 3))
            .contentShape(shape)
        }
        .buttonStyle(QuizOptionStyle())
        .disabled(look != .normal)
        .accessibilityValue(accessibilityText)
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 14) }

    @ViewBuilder private var icon: some View {
        switch look {
        case .sending: ProgressView()
        case .correct: Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
        case .wrong: Image(systemName: "xmark.circle.fill").foregroundStyle(.red)
        case .normal, .disabled, .selected: EmptyView()
        }
    }

    private var tint: Color? {
        switch look {
        case .correct: .green
        case .wrong: .red
        case .selected, .sending: theme.primary
        case .normal, .disabled: nil
        }
    }

    private var accessibilityText: String {
        switch look {
        case .correct: L10n.string("quiz_option_correct")
        case .wrong: L10n.string("quiz_option_wrong")
        case .sending: L10n.string("quiz_option_sending")
        case .normal, .disabled, .selected: ""
        }
    }
}

/// `.plain` làm mờ nút bị khóa, đáp án đúng / sai sẽ khó thấy: tự vẽ, màu do `Look` quyết.
private struct QuizOptionStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.6 : 1)
    }
}
