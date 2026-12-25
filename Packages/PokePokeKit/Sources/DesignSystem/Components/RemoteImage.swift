import SwiftUI

/// Ảnh từ URL: đang tải → vòng quay; lỗi / không có URL → Pokéball xám.
public struct RemoteImage: View {
    let url: URL?
    let size: CGFloat

    public init(url: URL?, size: CGFloat) {
        self.url = url
        self.size = size
    }

    public var body: some View {
        AsyncImage(url: url) { phase in
            switch phase {
            case .success(let image):
                image.resizable().scaledToFit()
            case .empty where url != nil:
                ProgressView()
            default:
                PokeballIcon(size: size * 0.6, style: AnyShapeStyle(.secondary))
            }
        }
        .frame(width: size, height: size)
    }
}

#Preview("RemoteImage") { RemoteImage(url: nil, size: 96).padding() }
#Preview("RemoteImage dark") { RemoteImage(url: nil, size: 96).padding().preferredColorScheme(.dark) }
