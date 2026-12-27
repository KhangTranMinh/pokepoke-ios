import SwiftUI

struct LinkRow<Icon: View>: View {
    let title: String
    var detail: String? = nil
    @ViewBuilder let icon: Icon

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Label {
                    Text(verbatim: title)
                } icon: {
                    icon
                }
                if let detail {
                    Text(verbatim: detail).font(.footnote).foregroundStyle(.secondary)
                }
            }
            Spacer()
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
        }
        .contentShape(Rectangle())
    }
}
