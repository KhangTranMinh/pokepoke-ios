import AuthDomain
import CreditDomain
import FavouriteDomain
import Foundation
import PokemonDomain

public enum Fixtures {
    public static func creditEntry(_ id: Int) -> CreditEntry {
        CreditEntry(id: id, amount: 1, balanceAfter: id, reason: .welcome, createdAt: Date(timeIntervalSince1970: 0))
    }

    public static func creditPage(_ ids: [Int], next: String? = nil) -> CreditPage {
        CreditPage(items: ids.map { creditEntry($0) }, nextCursor: next)
    }

    public static func summary(_ id: Int, name: String? = nil) -> PokemonSummary {
        let base = "https://dev.pokepoke-khang.duckdns.org/images"
        return PokemonSummary(
            id: id, name: name ?? "pokemon-\(id)",
            imageURL: URL(string: "\(base)/artwork/\(id).png") ?? URL(fileURLWithPath: "/"),
            thumbnailURL: URL(string: "\(base)/thumb/\(id).png") ?? URL(fileURLWithPath: "/"))
    }

    public static func summaries(_ ids: ClosedRange<Int>) -> [PokemonSummary] { ids.map { summary($0) } }

    public static func session(_ userId: String = "u1") -> Session {
        Session(userId: userId, email: "ash@example.com", displayName: "Ash", loggedInAt: Date(timeIntervalSince1970: 0))
    }

    public static func favourite(_ id: Int, at seconds: TimeInterval = 0) -> FavouritePokemon {
        FavouritePokemon(pokemon: summary(id), addedAt: Date(timeIntervalSince1970: seconds))
    }
}
