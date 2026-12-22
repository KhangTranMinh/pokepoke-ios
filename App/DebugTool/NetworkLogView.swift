import SwiftUI

struct NetworkLogView: View {
    let log: NetworkLog

    var body: some View {
        List(log.entries) { entry in
            NavigationLink {
                NetworkEntryView(entry: entry)
            } label: {
                NetworkRow(entry: entry)
            }
        }
        .overlay {
            if log.entries.isEmpty {
                ContentUnavailableView {
                    Label {
                        Text(verbatim: "No requests yet")
                    } icon: {
                        Image(systemName: "network")
                    }
                }
            }
        }
        .navigationTitle(Text(verbatim: "Network log"))
        .toolbar {
            Button {
                log.clear()
            } label: {
                Text(verbatim: "Clear")
            }
        }
    }
}

private struct NetworkRow: View {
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

private struct NetworkEntryView: View {
    let entry: NetworkLogEntry
    var body: some View {
        List {
            Section {
                DebugRow(title: "URL", value: entry.url)
                DebugRow(title: "Status", value: entry.status.map(String.init) ?? "—")
                DebugRow(title: "Duration", value: "\(entry.durationMs) ms")
                if let error = entry.errorDescription { DebugRow(title: "Error", value: error) }
            } header: {
                Text(verbatim: entry.method)
            }
            Section {
                ForEach(entry.requestHeaders.sorted { $0.key < $1.key }, id: \.key) { DebugRow(title: $0.key, value: $0.value) }
            } header: {
                Text(verbatim: "Request headers")
            }
            if let body = entry.requestBody {
                Section {
                    CodeText(text: body)
                } header: {
                    Text(verbatim: "Request body")
                }
            }
            if let body = entry.responseBody {
                Section {
                    CodeText(text: body)
                } header: {
                    Text(verbatim: "Response body")
                }
            }
        }
        .navigationTitle(Text(verbatim: NetworkRow.pathAndQuery(entry.url)))
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct CodeText: View {
    let text: String
    var body: some View {
        Text(verbatim: text).font(.caption.monospaced()).textSelection(.enabled)
    }
}
