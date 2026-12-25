import SwiftUI

struct DebugRow: View {
    let title: String
    let value: String
    var body: some View {
        LabeledContent {
            Text(verbatim: value).font(.callout.monospaced()).textSelection(.enabled).multilineTextAlignment(.trailing)
        } label: {
            Text(verbatim: title)
        }
    }
}
