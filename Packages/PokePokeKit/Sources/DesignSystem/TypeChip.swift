import SwiftUI

/// Chip tên type Pokémon (màu nền / chữ do nơi gọi chọn, xem `PokeColor.prefersWhiteText`).
public struct TypeChip: View {
    let text: String
    let background: Color
    let foreground: Color

    public init(_ text: String, background: Color, foreground: Color) {
        self.text = text
        self.background = background
        self.foreground = foreground
    }

    public var body: some View {
        Text(verbatim: text)
            .font(.caption.bold())
            .foregroundStyle(foreground)
            .padding(.horizontal, 12)
            .padding(.vertical, 4)
            .background(background, in: Capsule())
    }
}

#Preview("TypeChip") { TypeChipSamples() }
#Preview("TypeChip dark") { TypeChipSamples().preferredColorScheme(.dark) }

private struct TypeChipSamples: View {
    var body: some View {
        HStack {
            TypeChip("fire", background: Color(UIColor(hex: 0xEE8130)), foreground: .white)
            TypeChip("electric", background: Color(UIColor(hex: 0xF7D02C)), foreground: .black)
        }
        .padding()
    }
}
