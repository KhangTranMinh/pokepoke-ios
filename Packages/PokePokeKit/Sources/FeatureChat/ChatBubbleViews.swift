import Core
import DesignSystem
import Domain
import Localization
import SwiftUI

/// Các bubble của một câu trả lời. `isTyping`: chữ hiện dần, lần lượt từng bubble chữ.
struct AssistantBubbles: View {
    let bubbles: [ChatBubble]
    let isTyping: Bool
    let showPokemon: (Int) -> Void
    let finished: () -> Void

    @State private var revealed = 0

    /// Số ký tự của các bubble chữ đứng trước bubble `index`.
    private func offset(_ index: Int) -> Int {
        bubbles.prefix(index).reduce(0) { $0 + Self.typedCount($1) }
    }

    private static func typedCount(_ bubble: ChatBubble) -> Int {
        switch bubble {
        case .text(let text), .unknown(let text): text.count
        default: 0
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(bubbles.enumerated()), id: \.offset) { index, bubble in
                ChatBubbleView(
                    bubble: bubble, visible: isTyping ? max(0, revealed - offset(index)) : nil,
                    showPokemon: showPokemon)
            }
        }
        .task(id: isTyping) {
            guard isTyping else { return }
            let total = offset(bubbles.count)
            while revealed < total {
                do { try await Task.sleep(for: .milliseconds(20)) } catch { return }
                revealed += 2
            }
            finished()
        }
    }
}

struct ChatBubbleView: View {
    let bubble: ChatBubble
    /// nil = hiện hết.
    var visible: Int?
    let showPokemon: (Int) -> Void

    var body: some View {
        switch bubble {
        case .text(let text), .unknown(let text):
            textBubble(text)
        case .image(let id, let url, let fallback):
            Button {
                showPokemon(id)
            } label: {
                RemoteImage(url: url, size: 220).chatCard()
            }
            .buttonStyle(.plain)
            .accessibilityLabel(fallback)
            .accessibilityIdentifier("chat_image_\(id)")
        case .pokemonCard(let pokemon, _):
            PokemonRow(pokemon: pokemon, showPokemon: showPokemon).chatCard()
        case .pokemonList(let items, _):
            PokemonStrip(items: items, showPokemon: showPokemon)
        case .stats(let pokemon, let stats, let total, _):
            StatsBubble(pokemon: pokemon, stats: stats, total: total, showPokemon: showPokemon)
        case .evolutionChain(let root, _):
            ScrollView(.horizontal, showsIndicators: false) {
                EvolutionTree(stage: root, showPokemon: showPokemon).padding(12)
            }
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
        case .compare(let left, let right, _):
            CompareBubble(left: left, right: right, showPokemon: showPokemon)
        }
    }

    /// Phần chưa "gõ" tới vẫn chiếm chỗ (trong suốt) để bubble không nhảy kích thước.
    private func textBubble(_ text: String) -> some View {
        var styled = AttributedString(text)
        if let visible, visible < text.count {
            let start = styled.characters.index(styled.startIndex, offsetBy: visible)
            styled[start...].foregroundColor = .clear
        }
        return Text(styled)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
            .accessibilityLabel(L10n.string("chat_assistant", text))
    }
}

extension View {
    fileprivate func chatCard() -> some View {
        padding(12)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
    }
}

private func typeNames(_ types: [PokemonType]) -> some View {
    // Xếp dọc khi không đủ ngang (chữ lớn, cột hẹp).
    ViewThatFits(in: .horizontal) {
        HStack(spacing: 4) { typeChips(types) }
        VStack(spacing: 4) { typeChips(types) }
    }
}

private func typeChips(_ types: [PokemonType]) -> some View {
    ForEach(types, id: \.self) { type in
        TypeChip(
            L10n.string("details_type_\(type.rawValue)"), background: PokeColor.primaryContainer,
            foreground: .primary)
    }
}

/// Ảnh + tên + hệ, bấm mở Details.
struct PokemonTile: View {
    let pokemon: ChatPokemon
    var imageSize: CGFloat = 88
    let showPokemon: (Int) -> Void

    var body: some View {
        Button {
            showPokemon(pokemon.summary.id)
        } label: {
            VStack(spacing: 4) {
                RemoteImage(url: pokemon.summary.thumbnailURL, size: imageSize)
                Text(verbatim: PokemonFormat.displayName(pokemon.summary.name))
                    .font(.headline)
                    .multilineTextAlignment(.center)
                typeNames(pokemon.types)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("chat_pokemon_\(pokemon.summary.id)")
    }
}

/// Thẻ một Pokémon: ảnh bên trái, tên và hệ bên phải; chữ cỡ accessibility thì xếp dọc.
struct PokemonRow: View {
    let pokemon: ChatPokemon
    let showPokemon: (Int) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Button {
            showPokemon(pokemon.summary.id)
        } label: {
            let layout =
                typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 12))
            layout {
                RemoteImage(url: pokemon.summary.thumbnailURL, size: 72)
                VStack(alignment: typeSize.isAccessibilitySize ? .center : .leading, spacing: 4) {
                    Text(verbatim: PokemonFormat.displayName(pokemon.summary.name)).font(.headline)
                    typeNames(pokemon.types)
                }
                // Xếp dọc thì mũi tên đứng lẻ, bỏ.
                if !typeSize.isAccessibilitySize {
                    Image(systemName: "chevron.right").foregroundStyle(.secondary).accessibilityHidden(true)
                }
            }
            .frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : nil)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("chat_pokemon_\(pokemon.summary.id)")
    }
}

struct PokemonStrip: View {
    let items: [ChatPokemon]
    let showPokemon: (Int) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 8) {
                ForEach(items, id: \.summary.id) { item in
                    PokemonTile(pokemon: item, showPokemon: showPokemon)
                        .frame(width: typeSize.isAccessibilitySize ? 220 : 130)
                        .chatCard()
                }
            }
        }
    }
}

private func statName(_ type: StatType) -> String {
    L10n.string("details_stat_\(type.rawValue.replacing("-", with: "_"))")
}

struct StatsBubble: View {
    let pokemon: ChatPokemon
    let stats: [PokemonStat]
    let total: Int
    let showPokemon: (Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            PokemonRow(pokemon: pokemon, showPokemon: showPokemon)
            ForEach(stats, id: \.type) { stat in
                VStack(spacing: 2) {
                    valueRow(statName(stat.type), stat.baseValue)
                    ProgressView(value: min(Double(stat.baseValue), 255), total: 255).accessibilityHidden(true)
                }
                .accessibilityElement(children: .combine)
            }
            valueRow(L10n.string("chat_total"), total).bold().accessibilityElement(children: .combine)
        }
        .frame(maxWidth: 420)
        .chatCard()
    }

    private func valueRow(_ name: String, _ value: Int) -> some View {
        HStack {
            Text(verbatim: name)
            Spacer()
            Text(verbatim: String(value)).monospacedDigit()
        }
        .font(.subheadline)
    }
}

/// Chuỗi tiến hóa: nhiều nhánh xếp dọc.
struct EvolutionTree: View {
    let stage: EvolutionStage
    let showPokemon: (Int) -> Void

    var body: some View {
        HStack(spacing: 8) {
            Button {
                showPokemon(stage.pokemon.id)
            } label: {
                VStack(spacing: 2) {
                    RemoteImage(url: stage.pokemon.thumbnailURL, size: 64)
                    Text(verbatim: PokemonFormat.displayName(stage.pokemon.name)).font(.caption).lineLimit(1)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("chat_evolution_\(stage.pokemon.id)")
            if !stage.evolvesTo.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(stage.evolvesTo, id: \.pokemon.id) { child in
                        HStack(spacing: 8) {
                            VStack(spacing: 2) {
                                Image(systemName: "arrow.right")
                                if let condition = child.condition {
                                    Text(verbatim: Self.text(condition)).font(.caption2).foregroundStyle(.secondary)
                                }
                            }
                            EvolutionTree(stage: child, showPokemon: showPokemon)
                        }
                    }
                }
            }
        }
    }

    /// Cùng text với Details (các Feature không phụ thuộc nhau).
    static func text(_ condition: EvolutionCondition) -> String {
        switch condition.trigger {
        case .levelUp:
            if let level = condition.minLevel { return L10n.string("details_evo_level", level) }
        case .useItem:
            if let item = condition.item {
                return L10n.string("details_evo_item", PokemonFormat.displayName(item))
            }
        case .trade: return L10n.string("details_evo_trade")
        case .other: break
        }
        return L10n.string("details_evo_other")
    }
}

/// Hai Pokémon cạnh nhau, không tô con nào hơn. Chữ cỡ accessibility: xếp dọc.
struct CompareBubble: View {
    let left: ChatCompareSide
    let right: ChatCompareSide
    let showPokemon: (Int) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    struct Row: Identifiable {
        let id: String
        let left: String
        let right: String
    }

    var rows: [Row] {
        func value(_ side: ChatCompareSide, _ type: StatType) -> String {
            side.stats.first { $0.type == type }.map { String($0.baseValue) } ?? L10n.string("details_value_none")
        }
        var rows = left.stats.map {
            Row(id: statName($0.type), left: String($0.baseValue), right: value(right, $0.type))
        }
        rows.append(Row(id: L10n.string("chat_total"), left: String(left.total), right: String(right.total)))
        rows.append(
            Row(
                id: L10n.string("details_height"), left: height(left.heightDecimeters),
                right: height(right.heightDecimeters)))
        rows.append(
            Row(
                id: L10n.string("details_weight"), left: weight(left.weightHectograms),
                right: weight(right.weightHectograms)))
        return rows
    }

    private func height(_ value: Int) -> String { L10n.string("details_height_value", Double(value) / 10) }
    private func weight(_ value: Int) -> String { L10n.string("details_weight_value", Double(value) / 10) }

    private func name(_ side: ChatCompareSide) -> String { PokemonFormat.displayName(side.pokemon.summary.name) }

    var body: some View {
        VStack(spacing: 8) {
            if typeSize.isAccessibilitySize {
                PokemonTile(pokemon: left.pokemon, showPokemon: showPokemon)
                PokemonTile(pokemon: right.pokemon, showPokemon: showPokemon)
            } else {
                HStack(alignment: .top) {
                    PokemonTile(pokemon: left.pokemon, showPokemon: showPokemon).frame(maxWidth: .infinity)
                    PokemonTile(pokemon: right.pokemon, showPokemon: showPokemon).frame(maxWidth: .infinity)
                }
            }
            ForEach(rows) { row in
                Divider()
                VStack(spacing: 2) {
                    Text(verbatim: row.id).font(.caption).foregroundStyle(.secondary)
                    if typeSize.isAccessibilitySize {
                        Text(verbatim: "\(name(left)): \(row.left)")
                        Text(verbatim: "\(name(right)): \(row.right)")
                    } else {
                        HStack {
                            Text(verbatim: row.left).frame(maxWidth: .infinity)
                            Text(verbatim: row.right).frame(maxWidth: .infinity)
                        }
                    }
                }
                .font(.subheadline.monospacedDigit())
                .multilineTextAlignment(.center)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(row.id): \(name(left)) \(row.left), \(name(right)) \(row.right)")
            }
        }
        .frame(maxWidth: 420)
        .chatCard()
    }
}
