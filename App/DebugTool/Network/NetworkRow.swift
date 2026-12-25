import SwiftUI

struct NetworkRow: View {
    let entry: NetworkLogEntry
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(verbatim: entry.method).font(.caption.monospaced().bold())
                Text(verbatim: entry.status.map(String.init) ?? "ERR").font(.caption.monospaced().bold())
                    .foregroundStyle(Self.color(entry.status))
                Spacer()
                Text(verbatim: "\(entry.startedAt.formatted(date: .omitted, time: .standard)) · \(entry.durationMs) ms")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Text(verbatim: Self.pathAndQuery(entry.url)).font(.footnote.monospaced()).lineLimit(2)
        }
    }

    static func color(_ status: Int?) -> Color {
        switch status {
        case .some(200..<300): .green
        case .some(400..<500): .orange
        default: .red
        }
    }

    static func pathAndQuery(_ url: String) -> String {
        guard let components = URLComponents(string: url) else { return url }
        return components.path + (components.query.map { "?\($0)" } ?? "")
    }
}
