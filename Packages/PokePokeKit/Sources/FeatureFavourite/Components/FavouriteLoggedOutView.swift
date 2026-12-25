import DesignSystem
import Localization
import SwiftUI

/// Không biết ViewModel → preview được.
struct FavouriteLoggedOutView: View {
    let login: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label(L10n.string("favourite_login_title"), systemImage: "lock")
        } actions: {
            Button(L10n.string("favourite_login_action"), action: login)
                .pokeProminentButton()
                .accessibilityIdentifier("favourite_login")
        }
    }
}
