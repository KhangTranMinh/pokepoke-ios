import AuthDomain
import DesignSystem
import Localization
import SwiftUI

struct AccountRow: View {
    let session: Session
    var avatarImageURL: URL? = nil
    var avatarFrameId: String? = nil

    var body: some View {
        HStack(spacing: 16) {
            AvatarView(
                initial: session.displayName.first.map { String($0).uppercased() } ?? "", imageURL: avatarImageURL,
                frame: AvatarFrame(id: avatarFrameId))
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
