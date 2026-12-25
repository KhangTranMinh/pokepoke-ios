import Foundation
import SwiftData

public enum AppDatabase {
    static let schema = Schema([CachedPokemon.self, CachedFavourite.self, CacheValue.self, CachedEvent.self])

    /// App: file mặc định trong Application Support. Test: `inMemory: true`.
    /// Đổi schema khi chưa phát hành: lỗi mở store → xóa store rồi tạo lại (chỉ là cache).
    public static func makeContainer(inMemory: Bool = false) throws -> ModelContainer {
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: inMemory)
        do {
            return try ModelContainer(for: schema, configurations: configuration)
        } catch  where !inMemory {
            try? FileManager.default.removeItem(at: configuration.url)
            return try ModelContainer(for: schema, configurations: configuration)
        }
    }
}
