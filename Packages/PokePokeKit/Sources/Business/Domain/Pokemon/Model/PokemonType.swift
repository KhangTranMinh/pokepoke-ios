import Foundation

public enum PokemonType: String, Equatable, Sendable, CaseIterable {
    case normal, fire, water, electric, grass, ice, fighting, poison, ground, flying, psychic, bug, rock, ghost,
        dragon, dark, steel, fairy, unknown
    public init(key: String) { self = PokemonType(rawValue: key) ?? .unknown }
}
