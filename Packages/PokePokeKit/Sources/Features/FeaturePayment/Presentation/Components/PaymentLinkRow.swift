import SwiftUI

/// Hàng mở màn khác trong List.
struct PaymentLinkRow<Icon: View>: View {
    let title: String
    @ViewBuilder let icon: Icon

    var body: some View {
        HStack {
            Label {
                Text(verbatim: title)
            } icon: {
                icon
            }
            Spacer()
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
        .contentShape(Rectangle())
    }
}
