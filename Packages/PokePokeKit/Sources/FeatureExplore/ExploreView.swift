import DesignSystem
import Localization
import SwiftUI

public struct ExploreView: View {
    let viewModel: ExploreViewModel

    public init(viewModel: ExploreViewModel) { self.viewModel = viewModel }

    public var body: some View {
        ExploreContent(cards: viewModel.cards, showsLoginHint: viewModel.showsLoginHint, open: viewModel.open)
            .navigationTitle(L10n.string("explore_title"))
    }
}

/// Không biết ViewModel → preview được.
struct ExploreContent: View {
    let cards: [ExploreCard]
    let showsLoginHint: Bool
    let open: (ExploreCard) -> Void

    var body: some View {
        ScrollView {
            // iPhone một cột; iPad đủ rộng thì hai cột.
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 320), spacing: 16, alignment: .top)], spacing: 16) {
                ForEach(cards) { card in
                    Button {
                        open(card)
                    } label: {
                        ExploreCardView(card: card, showsLoginHint: showsLoginHint)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("explore_card_\(card.id)")
                }
            }
            .padding(16)
            .frame(maxWidth: 900)
            .frame(maxWidth: .infinity)
        }
        .background(Color(.systemGroupedBackground))
    }
}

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

/// Thẻ của I27 / I29, chỉ để xem trước.
private let previewCards = [
    ExploreCard(id: "quiz", route: .creditHistory, systemImage: "questionmark.circle"),
    ExploreCard(id: "rewards", route: .creditHistory, systemImage: "gift"),
]

#Preview("Explore") {
    NavigationStack {
        ExploreContent(cards: previewCards, showsLoginHint: true, open: { _ in })
            .navigationTitle(L10n.string("explore_title"))
    }
}
#Preview("Explore logged in dark") {
    NavigationStack {
        ExploreContent(cards: previewCards, showsLoginHint: false, open: { _ in })
            .navigationTitle(L10n.string("explore_title"))
    }
    .preferredColorScheme(.dark)
}
