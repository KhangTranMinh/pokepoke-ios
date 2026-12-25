import FeatureDetails
import SwiftUI

/// Giữ ViewModel của Details suốt đời màn (`destination` được gọi lại mỗi lần body của RootView chạy).
struct DetailsScreen: View {
    @State private var viewModel: DetailsViewModel

    init(container: AppContainer, pokemonId: Int) {
        _viewModel = State(initialValue: container.makeDetailsViewModel(pokemonId: pokemonId))
    }

    var body: some View { DetailsView(viewModel: viewModel) }
}
