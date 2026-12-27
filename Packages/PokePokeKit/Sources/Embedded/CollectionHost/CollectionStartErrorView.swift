import DesignSystem
import Localization
import SwiftUI

/// Engine Flutter không lên được: báo lỗi thay cho màn trắng, vẫn đóng được.
struct CollectionStartErrorView: View {
    let retry: () -> Void
    let close: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label(L10n.string("collection_error_title"), systemImage: "exclamationmark.triangle")
        } description: {
            Text(L10n.string("collection_error_message"))
        } actions: {
            Button(L10n.string("ui_retry"), action: retry).pokeProminentButton()
            Button(L10n.string("collection_error_close"), action: close)
        }
    }
}

#Preview("Error") { CollectionStartErrorView(retry: {}, close: {}) }
#Preview("Error dark") { CollectionStartErrorView(retry: {}, close: {}).preferredColorScheme(.dark) }
