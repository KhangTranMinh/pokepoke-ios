import Foundation

public struct PokemonStat: Equatable, Sendable {
    public let type: StatType
    public let baseValue: Int
    public init(type: StatType, baseValue: Int) { self.type = type; self.baseValue = baseValue }
}

public enum StatType: String, Equatable, Sendable, CaseIterable {
    case hp, attack, defense, specialAttack = "special-attack", specialDefense = "special-defense", speed, unknown
    public init(key: String) { self = StatType(rawValue: key) ?? .unknown }
}
