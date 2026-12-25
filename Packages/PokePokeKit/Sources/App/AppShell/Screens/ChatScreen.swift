import FeatureChat
import SwiftUI

/// Giữ ViewModel của chat suốt đời màn; container giữ cùng object khi màn bị dựng lại.
struct ChatScreen: View {
    @State private var viewModel: ChatViewModel

    init(container: AppContainer) { _viewModel = State(initialValue: container.currentChatViewModel()) }

    var body: some View { ChatView(viewModel: viewModel) }
}
