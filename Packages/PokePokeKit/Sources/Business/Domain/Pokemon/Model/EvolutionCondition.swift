import Foundation

public struct EvolutionCondition: Equatable, Sendable {
    public let trigger: EvolutionTrigger
    public let minLevel: Int?
    public let item: String?  // key API, vd. "thunder-stone"
    public init(trigger: EvolutionTrigger, minLevel: Int?, item: String?) {
        self.trigger = trigger; self.minLevel = minLevel; self.item = item
    }
}

public enum EvolutionTrigger: String, Equatable, Sendable {
    case levelUp = "level-up", useItem = "use-item", trade = "trade", other
    public init(key: String) { self = EvolutionTrigger(rawValue: key) ?? .other }
}
