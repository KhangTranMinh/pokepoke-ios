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
