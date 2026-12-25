import Localization
import SwiftUI
import Types

extension View {
    /// Alert cho lỗi một lần (vd. làm mới thất bại, thêm favourite thất bại). Đóng → `error = nil`.
    /// `.cancelled` không bao giờ được gán vào đây (ViewModel bỏ qua).
    public func errorAlert(_ error: Binding<AppError?>) -> some View {
        alert(
            error.wrappedValue?.title ?? "",
            isPresented: Binding(get: { error.wrappedValue != nil }, set: { if !$0 { error.wrappedValue = nil } }),
            presenting: error.wrappedValue
        ) { _ in
            Button(L10n.string("designsystem_ok"), role: .cancel) {}
        } message: { error in
            Text(error.message)
        }
    }
}
