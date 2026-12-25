import SwiftUI

/// Thẻ Pokémon trong lưới (Home, Favourite, kết quả tìm). Ảnh tải bằng RemoteImage (URLCache giữ ảnh).
public struct PokemonCard: View {
    let title: String
    let overline: String
    let imageURL: URL

    public init(title: String, overline: String, imageURL: URL) {
        self.title = title
        self.overline = overline
        self.imageURL = imageURL
    }

    @Environment(\.dynamicTypeSize) private var typeSize

    public var body: some View {
        VStack(spacing: 4) {
            RemoteImage(url: imageURL, size: 96)
            Text(overline).font(.caption).foregroundStyle(.secondary)
            Text(title).font(.headline).lineLimit(typeSize.isAccessibilitySize ? 2 : 1)
                .minimumScaleFactor(typeSize.isAccessibilitySize ? 0.6 : 1)
        }
        .frame(maxWidth: .infinity)
        .padding(12)
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 16))
        .contentShape(RoundedRectangle(cornerRadius: 16))
    }
}

/// Lưới tự đổi số cột theo bề rộng (iPhone 2–3 cột, iPad nhiều hơn).
public let pokemonGridColumns = [GridItem(.adaptive(minimum: 150), spacing: 12)]

/// Chữ cỡ accessibility: card rộng hơn (iPhone 1 cột) để tên không bị cắt.
public let pokemonGridColumnsLargeText = [GridItem(.adaptive(minimum: 300), spacing: 12)]

#Preview("PokemonCard") { PokemonCardSample() }
#Preview("PokemonCard dark") { PokemonCardSample().preferredColorScheme(.dark) }

private struct PokemonCardSample: View {
    var body: some View {
        PokemonCard(
            title: "Pikachu", overline: "#0025",
            imageURL: URL(string: "https://dev.pokepoke-khang.duckdns.org/images/thumb/25.png") ?? URL(fileURLWithPath: "/")
        )
        .frame(width: 170)
        .padding()
    }
}
