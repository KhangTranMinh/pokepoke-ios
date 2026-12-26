import SwiftUI

struct LinkRow: View {
    let title: String
    let systemImage: String
    var detail: String? = nil

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Label(title, systemImage: systemImage)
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
