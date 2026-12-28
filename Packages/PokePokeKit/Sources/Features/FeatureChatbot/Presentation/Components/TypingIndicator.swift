import Localization
import SwiftUI

struct TypingIndicator: View {
    var body: some View {
        HStack(spacing: 8) {
            ProgressView()
            Text(L10n.string("chatbot_typing")).font(.footnote).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
