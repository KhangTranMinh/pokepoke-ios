import SwiftUI

/// Không biết ViewModel → preview được.
struct ExploreContent: View {
    let cards: [ExploreCard]
    let showsLoginHint: Bool
    let open: (ExploreCard) -> Void

    var body: some View {
        ScrollView {
            // iPhone một cột; iPad đủ rộng thì hai cột.
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 320), spacing: 12, alignment: .top)], spacing: 12) {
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
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: 900)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(Color(.systemGroupedBackground))
    }
}
