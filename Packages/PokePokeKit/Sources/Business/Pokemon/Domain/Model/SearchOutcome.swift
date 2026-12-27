import Foundation

public let pokemonSearchLimit = 20  // backend cho 1..50

public enum SearchOutcome: Equatable, Sendable {
    case found([PokemonSummary], isOffline: Bool)  // không rỗng, theo thứ tự server xếp hạng
    case notFound
}
