import SwiftUI

struct LinkRow<Icon: View>: View {
    let title: String
    var detail: String? = nil
    @ViewBuilder let icon: Icon

    var body: some View {
        HStack {
            RowLabel(title: title, details: detail.map { [$0] } ?? []) { icon }
            Spacer()
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
        }
        .contentShape(Rectangle())
    }
}
