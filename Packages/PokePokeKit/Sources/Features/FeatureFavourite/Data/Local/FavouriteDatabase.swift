import Storage
import SwiftData

/// Cache favourite.
public enum FavouriteDatabase {
    static let schema = Schema([CachedFavourite.self])

    /// App: file `favourite.store` trong Application Support. Test: `inMemory: true`.
    public static func makeContainer(inMemory: Bool = false) throws -> ModelContainer {
        try .recreatingIfUnreadable(
            schema: schema,
            configuration: ModelConfiguration("favourite", schema: schema, isStoredInMemoryOnly: inMemory))
    }
}
