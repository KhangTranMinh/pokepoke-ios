import FeatureProfile
import SwiftUI

/// Giữ ViewModel của Sessions suốt đời màn (cùng lý do với `DetailsScreen`).
struct SessionsScreen: View {
    @State private var viewModel: SessionsViewModel

    init(container: AppContainer) { _viewModel = State(initialValue: container.makeSessionsViewModel()) }

    var body: some View { SessionsView(viewModel: viewModel) }
}
