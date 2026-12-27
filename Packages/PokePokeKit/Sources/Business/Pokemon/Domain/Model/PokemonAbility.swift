import Foundation

public struct PokemonAbility: Equatable, Sendable {
    public let name: String  // key API, vd. "overgrow"
    public let isHidden: Bool
    public init(name: String, isHidden: Bool) { self.name = name; self.isHidden = isHidden }
}
