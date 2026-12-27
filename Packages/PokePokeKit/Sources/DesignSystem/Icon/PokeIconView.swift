import SwiftUI

/// Vẽ một `PokeIcon`, màu theo `foregroundStyle` (riêng credit luôn màu vàng). SF Symbol lớn theo font; ảnh vector lớn theo Dynamic Type.
public struct PokeIconView: View {
    let icon: PokeIcon
    let assetSize: CGFloat?
    @ScaledMetric(relativeTo: .body) private var bodySize: CGFloat = 22

    /// - size: cạnh cố định cho ảnh vector (nút cỡ cố định, số lớn); nil = theo chữ thường.
    public init(_ icon: PokeIcon, size: CGFloat? = nil) {
        self.icon = icon
        assetSize = size
    }

    public var body: some View {
        if icon == .credit {
            image.foregroundStyle(PokeColor.gold)
        } else {
            image
        }
    }

    @ViewBuilder private var image: some View {
        switch icon.source {
        case .symbol(let name):
            if let assetSize {
                Image(systemName: name).font(.system(size: assetSize * 0.8))
            } else {
                Image(systemName: name)
            }
        case .asset(let name):
            Image(name, bundle: PokeIcon.assetBundle)
                .resizable()
                .scaledToFit()
                .frame(width: assetSize ?? bodySize, height: assetSize ?? bodySize)
                .accessibilityHidden(true)
        }
    }
}

#Preview("Icons") {
    VStack(spacing: 16) {
        ForEach(PokeIcon.allCases, id: \.self) { PokeIconView($0) }
    }
}
