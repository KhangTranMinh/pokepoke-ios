import SwiftUI
import UIKit

/// Avatar của user kèm khung. Chưa chọn Pokémon hoặc ảnh chưa tải được → chữ cái đầu của tên.
public struct AvatarView: View {
    let initial: String
    let imageURL: URL?
    let frame: AvatarFrame?
    let size: CGFloat
    @Environment(\.pokeTheme) private var theme

    public init(initial: String, imageURL: URL?, frame: AvatarFrame?, size: CGFloat = 56) {
        self.initial = initial
        self.imageURL = imageURL
        self.frame = frame
        self.size = size
    }

    public var body: some View {
        content
            .frame(width: size, height: size)
            .background(theme.primaryContainer, in: Circle())
            .clipShape(Circle())
            .padding(frame == nil ? 0 : ringWidth + 2)
            .overlay {
                if let frame { ring(frame) }
            }
            .accessibilityHidden(true)
    }

    private var ringWidth: CGFloat { max(3, size / 16) }

    @ViewBuilder private var content: some View {
        AsyncImage(url: imageURL) { phase in
            if case .success(let image) = phase {
                image.resizable().scaledToFit()
            } else {
                Text(verbatim: initial)
                    .font(.system(size: size * 0.42, weight: .semibold))  // vừa vòng tròn cỡ cố định
            }
        }
    }

    private func ring(_ frame: AvatarFrame) -> some View {
        Circle()
            .strokeBorder(
                LinearGradient(
                    colors: frame.hexColors.map { Color(UIColor(hex: $0)) }, startPoint: .topLeading,
                    endPoint: .bottomTrailing),
                lineWidth: ringWidth
            )
            // Vàng có thêm ngôi sao: phân biệt không chỉ bằng màu.
            .overlay(alignment: .bottomTrailing) {
                if frame == .gold {
                    Image(systemName: "star.circle.fill")
                        .font(.system(size: size * 0.3))
                        .foregroundStyle(.white, Color(UIColor(hex: 0x8A6508)))
                }
            }
    }
}

#Preview("Avatar") {
    HStack {
        AvatarView(initial: "A", imageURL: nil, frame: nil)
        AvatarView(initial: "B", imageURL: nil, frame: .basic)
        AvatarView(initial: "C", imageURL: nil, frame: .gold, size: 96)
    }
}
