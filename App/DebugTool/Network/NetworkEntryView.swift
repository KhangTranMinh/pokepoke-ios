import SwiftUI

struct NetworkEntryView: View {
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
