import SwiftUI

struct CodeText: View {
    let text: String
    var body: some View {
        Text(verbatim: text).font(.caption.monospaced()).textSelection(.enabled)
    }
}
