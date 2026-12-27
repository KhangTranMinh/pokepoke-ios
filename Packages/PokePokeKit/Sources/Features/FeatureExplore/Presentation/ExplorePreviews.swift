import Localization
import SwiftUI

/// Thẻ của I27 / I29, chỉ để xem trước.
private let previewCards = [
    ExploreCard(id: "quiz", route: .creditHistory, systemImage: "questionmark.circle"),
    ExploreCard(id: "rewards", route: .creditHistory, systemImage: "gift"),
    ExploreCard(id: "collection", route: .creditHistory, systemImage: "rectangle.stack"),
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
