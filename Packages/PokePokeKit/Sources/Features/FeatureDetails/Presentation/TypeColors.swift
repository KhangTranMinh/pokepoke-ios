import DesignSystem
import PokemonDomain
import SwiftUI

/// Màu type Pokémon (contracts.md §3.2): cùng màu ở light / dark, nên không cần màu động.
extension PokemonType {
    var hex: UInt32 {
        switch self {
        case .normal: 0xA8A77A
        case .fire: 0xEE8130
        case .water: 0x6390F0
        case .electric: 0xF7D02C
        case .grass: 0x7AC74C
        case .ice: 0x96D9D6
        case .fighting: 0xC22E28
        case .poison: 0xA33EA1
        case .ground: 0xE2BF65
        case .flying: 0xA98FF3
        case .psychic: 0xF95587
        case .bug: 0xA6B91A
        case .rock: 0xB6A136
        case .ghost: 0x735797
        case .dragon: 0x6F35FC
        case .dark: 0x705746
        case .steel: 0xB7B7CE
        case .fairy: 0xD685AD
        case .unknown: 0x68A090
        }
    }

    var color: Color { Color(UIColor(hex: hex)) }
    var chipTextColor: Color { PokeColor.prefersWhiteText(hex: hex) ? .white : .black }
}
