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
