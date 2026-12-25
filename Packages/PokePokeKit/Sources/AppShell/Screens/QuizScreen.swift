import FeatureQuiz
import SwiftUI

/// Giữ ViewModel của quiz suốt đời màn (cùng lý do với `DetailsScreen`).
struct QuizScreen: View {
    @State private var viewModel: QuizViewModel

    init(container: AppContainer) { _viewModel = State(initialValue: container.makeQuizViewModel()) }

    var body: some View { QuizView(viewModel: viewModel) }
}
