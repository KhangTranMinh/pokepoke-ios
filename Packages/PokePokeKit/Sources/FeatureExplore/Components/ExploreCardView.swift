import DesignSystem
import Localization
import SwiftUI

/// Cả thẻ là một nút: VoiceOver đọc tên, giới thiệu, hành động, "cần đăng nhập".
struct ExploreCardView: View {
    let card: ExploreCard
    let showsLoginHint: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Image(systemName: card.systemImage)
                .font(.system(size: 56))
                .foregroundStyle(PokeColor.primary)
                .frame(maxWidth: .infinity, minHeight: 120)
                .background(PokeColor.primaryContainer, in: RoundedRectangle(cornerRadius: 12))
                .accessibilityHidden(true)
            Text(L10n.string("explore_\(card.id)_title")).font(.title3.bold())
            Text(L10n.string("explore_\(card.id)_text")).foregroundStyle(.secondary)
            VStack(spacing: 6) {
                Text(L10n.string("explore_\(card.id)_action"))
                    .font(.headline)
                    .foregroundStyle(PokeColor.onPrimary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(PokeColor.primary, in: Capsule())
                if showsLoginHint {
                    Text(L10n.string("explore_login_required")).font(.footnote).foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity)
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
        .contentShape(RoundedRectangle(cornerRadius: 16))
    }
}
