import Foundation

/// Model Domain không có conformance mã hoá JSON (Encodable / Decodable): cách lưu là việc của AppData (CacheRecords.swift).
/// thumbnailURL: list / grid / favourite / cây tiến hóa; imageURL: header Details. URL tuyệt đối do backend trả.
public struct PokemonSummary: Equatable, Hashable, Sendable {
    public let id: Int
    public let name: String          // key API, vd. "mr-mime"; hiển thị qua PokemonFormat.displayName
    public let imageURL: URL
    public let thumbnailURL: URL
    public init(id: Int, name: String, imageURL: URL, thumbnailURL: URL) {
        self.id = id; self.name = name; self.imageURL = imageURL; self.thumbnailURL = thumbnailURL
    }
}

public struct PokemonDetail: Equatable, Sendable {
    public let summary: PokemonSummary
    public let heightDecimeters: Int
    public let weightHectograms: Int
    public let baseExperience: Int?
    public let types: [PokemonType]          // theo thứ tự server
    public let abilities: [PokemonAbility]
    public let stats: [PokemonStat]
    public let evolutionChain: EvolutionStage   // gốc của chuỗi
    public init(summary: PokemonSummary, heightDecimeters: Int, weightHectograms: Int, baseExperience: Int?,
                types: [PokemonType], abilities: [PokemonAbility], stats: [PokemonStat], evolutionChain: EvolutionStage) {
        self.summary = summary; self.heightDecimeters = heightDecimeters; self.weightHectograms = weightHectograms
        self.baseExperience = baseExperience; self.types = types; self.abilities = abilities; self.stats = stats
        self.evolutionChain = evolutionChain
    }
}

public struct PokemonAbility: Equatable, Sendable {
    public let name: String      // key API, vd. "overgrow"
    public let isHidden: Bool
    public init(name: String, isHidden: Bool) { self.name = name; self.isHidden = isHidden }
}

public struct PokemonStat: Equatable, Sendable {
    public let type: StatType
    public let baseValue: Int
    public init(type: StatType, baseValue: Int) { self.type = type; self.baseValue = baseValue }
}

public struct EvolutionStage: Equatable, Sendable {
    public let pokemon: PokemonSummary
    public let condition: EvolutionCondition?   // nil ở gốc
    public let evolvesTo: [EvolutionStage]
    public init(pokemon: PokemonSummary, condition: EvolutionCondition?, evolvesTo: [EvolutionStage]) {
        self.pokemon = pokemon; self.condition = condition; self.evolvesTo = evolvesTo
    }
}

public struct EvolutionCondition: Equatable, Sendable {
    public let trigger: EvolutionTrigger
    public let minLevel: Int?
    public let item: String?     // key API, vd. "thunder-stone"
    public init(trigger: EvolutionTrigger, minLevel: Int?, item: String?) {
        self.trigger = trigger; self.minLevel = minLevel; self.item = item
    }
}

public enum EvolutionTrigger: String, Equatable, Sendable {
    case levelUp = "level-up", useItem = "use-item", trade = "trade", other
    public init(key: String) { self = EvolutionTrigger(rawValue: key) ?? .other }
}

public enum PokemonType: String, Equatable, Sendable, CaseIterable {
    case normal, fire, water, electric, grass, ice, fighting, poison, ground, flying, psychic, bug, rock, ghost,
         dragon, dark, steel, fairy, unknown
    public init(key: String) { self = PokemonType(rawValue: key) ?? .unknown }
}

public enum StatType: String, Equatable, Sendable, CaseIterable {
    case hp, attack, defense, specialAttack = "special-attack", specialDefense = "special-defense", speed, unknown
    public init(key: String) { self = StatType(rawValue: key) ?? .unknown }
}

/// Định dạng dữ liệu (không phải text UI, không dịch).
public enum PokemonFormat {
    /// 25 → "#0025", 10001 → "#10001".
    public static func displayId(_ id: Int) -> String {
        let digits = String(id)
        return "#" + String(repeating: "0", count: max(0, 4 - digits.count)) + digits
    }
    /// "mr-mime" → "Mr Mime", "pikachu" → "Pikachu".
    public static func displayName(_ apiName: String) -> String {
        apiName.split(separator: "-").map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined(separator: " ")
    }
}

/// Dữ liệu + cờ "đang hiện cache vì mất mạng".
public struct Snapshot<Value: Sendable>: Sendable {
    public let value: Value
    public let isOffline: Bool
    public init(_ value: Value, isOffline: Bool) { self.value = value; self.isOffline = isOffline }
}
extension Snapshot: Equatable where Value: Equatable {}

public let pokemonPageSize = 20
public let pokemonSearchLimit = 20   // backend cho 1..50

/// Một trang của list (vị trí offset ..< offset + items.count).
public struct PokemonPage: Equatable, Sendable {
    public let items: [PokemonSummary]
    public let isOffline: Bool           // trang lấy từ cache vì mất mạng
    public let endReached: Bool          // không còn trang sau
    public init(items: [PokemonSummary], isOffline: Bool, endReached: Bool) {
        self.items = items; self.isOffline = isOffline; self.endReached = endReached
    }
}

public enum SearchOutcome: Equatable, Sendable {
    case found([PokemonSummary], isOffline: Bool)   // không rỗng, theo thứ tự server xếp hạng
    case notFound
}
