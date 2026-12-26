import Storage
import SwiftData

/// Hàng chờ sự kiện.
public enum AnalyticsDatabase {
    static let schema = Schema([CachedEvent.self])

    /// App: file `analytics.store` trong Application Support. Test: `inMemory: true`.
    public static func makeContainer(inMemory: Bool = false) throws -> ModelContainer {
        try .recreatingIfUnreadable(
            schema: schema,
            configuration: ModelConfiguration("analytics", schema: schema, isStoredInMemoryOnly: inMemory))
    }
}
