import SwiftUI

/// Biểu tượng Pokéball vẽ bằng hình (không có SF Symbol). Màu theo `.tint`.
public struct PokeballIcon: View {
    let size: CGFloat
    let style: AnyShapeStyle

    public init(size: CGFloat) {
        self.init(size: size, style: AnyShapeStyle(.tint))
    }

    /// Cho `RemoteImage` đổi màu (vd. `.secondary`); modifier bên ngoài không đè được style bên trong.
    init(size: CGFloat, style: AnyShapeStyle) {
        self.size = size
        self.style = style
    }

    public var body: some View {
        ZStack {
            Circle().stroke(lineWidth: size * 0.08)
            Rectangle().frame(height: size * 0.08)
            Circle()
                .fill(.background)
                .overlay { Circle().stroke(lineWidth: size * 0.08) }
                .frame(width: size * 0.3, height: size * 0.3)
        }
        .foregroundStyle(style)
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

#Preview("PokeballIcon") { PokeballIcon(size: 96).padding() }
#Preview("PokeballIcon dark") { PokeballIcon(size: 96).padding().preferredColorScheme(.dark) }
