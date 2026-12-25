import SwiftUI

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
