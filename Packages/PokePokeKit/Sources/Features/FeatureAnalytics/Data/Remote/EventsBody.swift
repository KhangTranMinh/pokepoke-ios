import Foundation

struct EventsBody: Encodable {
    struct Event: Encodable {
        struct Properties: Encodable {
            let screen: String?
            let pokemonId: Int?
            let topic: String?
        }
        let id: String
        let name: String
        let sessionId: String
        let seq: Int
        let occurredAt: String
        let properties: Properties
    }
    let events: [Event]
}
