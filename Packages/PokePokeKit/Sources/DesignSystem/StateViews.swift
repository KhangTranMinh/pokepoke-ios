import Core
import Localization
import SwiftUI

/// Cuối lưới: đang tải trang sau / lỗi + Retry.
public struct LoadMoreFooter: View {
    let isLoading: Bool
    let error: AppError?
    let retry: () -> Void

    public init(isLoading: Bool, error: AppError?, retry: @escaping () -> Void) {
        self.isLoading = isLoading
        self.error = error
        self.retry = retry
    }

    public var body: some View {
        if isLoading {
            ProgressView().padding()
        } else if error != nil {
            VStack(spacing: 8) {
                Text(L10n.string("ui_load_more_error")).foregroundStyle(.secondary)
                Button(L10n.string("ui_retry"), action: retry)
            }
            .padding()
        }
    }
}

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
            Button(L10n.string("ui_retry"), action: retry).buttonStyle(.borderedProminent)
        }
    }
}

#Preview("Error") { ErrorView(error: .noConnection) {} }
#Preview("Error dark") { ErrorView(error: .noConnection) {}.preferredColorScheme(.dark) }

#Preview("LoadMoreFooter") { LoadMoreFooter(isLoading: false, error: .noConnection) {} }
#Preview("LoadMoreFooter dark") { LoadMoreFooter(isLoading: false, error: .noConnection) {}.preferredColorScheme(.dark) }
