import DesignSystem
import Localization
import SwiftUI

/// Thẻ gọn: hình nhỏ + chữ, dưới là lời nhắc đăng nhập và nút. Cả thẻ là một nút (đủ vùng chạm), VoiceOver đọc tên,
/// giới thiệu, "cần đăng nhập", hành động.
struct ExploreCardView: View {
    let card: ExploreCard
    let showsLoginHint: Bool
    @Environment(\.pokeTheme) private var theme
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // Chữ cỡ accessibility: xếp dọc.
        let isStacked = typeSize.isAccessibilitySize
        let header =
            isStacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 12))
        let footer =
            isStacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        VStack(alignment: .leading, spacing: 8) {
            header {
                Image(systemName: card.systemImage)
                    .font(.system(size: 24))  // ô cỡ cố định
                    .foregroundStyle(theme.primary)
                    .frame(width: 48, height: 48)
                    .background(theme.primaryContainer, in: RoundedRectangle(cornerRadius: 12))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.string("explore_\(card.id)_title")).font(.headline)
                    Text(L10n.string("explore_\(card.id)_text")).font(.subheadline).foregroundStyle(.secondary)
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            Spacer(minLength: 0)  // thẻ cùng hàng (iPad) cao bằng nhau, nút nằm đáy
            footer {
                if showsLoginHint {
                    Text(L10n.string("explore_login_required")).font(.footnote).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if !isStacked { Spacer(minLength: 0) }
                Text(L10n.string("explore_\(card.id)_action"))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(theme.onPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .frame(minHeight: 32)
                    .background(theme.primary, in: Capsule())
                    .frame(maxWidth: isStacked ? .infinity : nil, alignment: .trailing)
                    .layoutPriority(1)
            }
        }
        .multilineTextAlignment(.leading)
        .padding(12)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
        .contentShape(RoundedRectangle(cornerRadius: 16))
    }
}
