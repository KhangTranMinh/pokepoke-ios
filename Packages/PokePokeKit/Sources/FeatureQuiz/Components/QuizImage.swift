import Localization
import SwiftUI

/// Bóng đen, rồi mờ dần sang ảnh màu. Nền luôn sáng: bóng đen phải thấy được cả ở dark mode.
struct QuizImage: View {
    let silhouette: URL
    let reveal: URL?
    /// Chỉ có sau khi lộ đáp án.
    let name: String?

    /// Đổi giá trị → AsyncImage tải lại.
    @State private var attempt = 0

    var body: some View {
        ZStack {
            AsyncImage(url: silhouette) { phase in
                switch phase {
                case .success(let image): image.resizable().scaledToFit().opacity(reveal == nil ? 1 : 0)
                case .failure:
                    // Không thấy bóng đen thì không chơi được: cho tải lại.
                    if reveal == nil {
                        Button(L10n.string("ui_retry")) { attempt += 1 }.buttonStyle(.borderedProminent)
                    }
                default: ProgressView()
                }
            }
            .id(attempt)
            if let reveal {
                AsyncImage(url: reveal, transaction: Transaction(animation: .easeIn(duration: 0.4))) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFit().transition(.opacity)
                    } else if phase.error != nil {
                        Image(systemName: "photo").font(.largeTitle).foregroundStyle(.gray)
                    } else {
                        ProgressView()
                    }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: 280)
        .aspectRatio(1, contentMode: .fit)
        .background(Color(white: 0.95), in: RoundedRectangle(cornerRadius: 20))
        .environment(\.colorScheme, .light)  // vòng quay / nút trên nền sáng
        .accessibilityElement(children: .contain)
        .accessibilityLabel(name ?? L10n.string("quiz_silhouette"))
        .accessibilityAddTraits(.isImage)
    }
}
