import Localization
import SwiftUI

struct FavouriteEmptyView: View {
    var body: some View {
        ContentUnavailableView(
            L10n.string("favourite_empty_title"), systemImage: "heart",
            description: Text(L10n.string("favourite_empty_message")))
    }
}
