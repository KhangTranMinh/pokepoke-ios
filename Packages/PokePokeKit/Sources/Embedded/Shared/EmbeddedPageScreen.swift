import SwiftUI

/// Màn toàn màn hình cho mọi trang nhúng, nằm trong stack của tab: thanh điều hướng ẩn, trang tự vẽ nút đóng / quay lại.
/// Push (không `fullScreenCover`) để màn khác (nạp credit) đè lên rồi Back về đúng trang.
public struct EmbeddedPageScreen: View {
    let make: @MainActor () -> EmbeddedPage
    let closed: @MainActor () -> Void

    /// `make` chạy một lần khi màn hiện; `closed` chạy một lần khi trang bị gỡ.
    public init(make: @escaping @MainActor () -> EmbeddedPage, closed: @escaping @MainActor () -> Void) {
        self.make = make
        self.closed = closed
    }

    public var body: some View {
        EmbeddedPageView(make: make, closed: closed)
            .ignoresSafeArea()  // trang tự chừa safe area
            .toolbar(.hidden, for: .navigationBar)
    }
}
