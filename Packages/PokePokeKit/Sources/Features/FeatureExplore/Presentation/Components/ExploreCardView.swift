import DesignSystem
import Localization
import SwiftUI

/// Cả thẻ là nút: hình + chữ, mũi tên ở cuối. VoiceOver đọc tên, giới thiệu, "cần đăng nhập".
struct ExploreCardView: View {
    let card: ExploreCard
    let showsLoginHint: Bool
    @Environment(\.pokeTheme) private var theme
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // Chữ cỡ accessibility: hình và mũi tên một hàng, chữ xếp dưới, rộng cả thẻ.
        let isStacked = typeSize.isAccessibilitySize
        let layout =
            isStacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12)) : AnyLayout(HStackLayout(spacing: 16))
        layout {
            if isStacked {
                HStack {
                    tile
                    Spacer()
                    chevron
                }
            } else {
                tile
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(L10n.string("explore_\(card.id)_title")).font(.title3.weight(.semibold))
                Text(L10n.string("explore_\(card.id)_text")).font(.subheadline).foregroundStyle(.secondary)
                if showsLoginHint {
                    Text(L10n.string("explore_login_required")).font(.footnote).foregroundStyle(.secondary)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            if !isStacked { chevron }
        }
        .multilineTextAlignment(.leading)
        .padding(20)
        .frame(maxHeight: .infinity)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20))
        .contentShape(RoundedRectangle(cornerRadius: 20))
    }

    private var tile: some View {
        Image(systemName: card.systemImage)
            .font(.system(size: 32))  // ô cỡ cố định
            .foregroundStyle(theme.primary)
            .frame(width: 64, height: 64)
            .background(theme.primaryContainer, in: RoundedRectangle(cornerRadius: 16))
            .accessibilityHidden(true)
    }

    private var chevron: some View {
        Image(systemName: "chevron.right")
            .font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
            .accessibilityHidden(true)
    }
}
