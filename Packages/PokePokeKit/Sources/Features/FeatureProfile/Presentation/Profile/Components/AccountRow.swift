import AuthDomain
import DesignSystem
import Localization
import SwiftUI

struct AccountRow: View {
    let session: Session

    var body: some View {
        HStack(spacing: 16) {
            Text(verbatim: String(session.displayName.first.map { String($0).uppercased() } ?? ""))
                .font(.title2.weight(.semibold))
                .frame(width: 56, height: 56)
                .background(PokeColor.primaryContainer, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: session.displayName).font(.headline)
                Text(verbatim: session.email).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                Text(L10n.string("profile_logged_in_at", profileDateTime(session.loggedInAt)))
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}
