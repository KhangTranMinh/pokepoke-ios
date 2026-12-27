import Localization
import SwiftUI
import Types

/// Lỗi chiếm cả màn, có nút Retry.
public struct ErrorView: View {
    let error: AppError
    let retry: () -> Void

    public init(error: AppError, retry: @escaping () -> Void) {
        self.error = error
        self.retry = retry
    }

    public var body: some View {
        ContentUnavailableView {
            Label(error.title, systemImage: "exclamationmark.triangle")
        } description: {
            Text(error.message)
        } actions: {
            Button(L10n.string("ui_retry"), action: retry).pokeProminentButton()
        }
    }
}

#Preview("Error") { ErrorView(error: .noConnection) {} }
#Preview("Error dark") { ErrorView(error: .noConnection) {}.preferredColorScheme(.dark) }
