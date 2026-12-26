import Foundation
import SwiftData

extension ModelContainer {
    /// Store SwiftData chỉ là cache / hàng chờ: mở lỗi (vd. đổi schema khi chưa phát hành) → xóa file rồi tạo lại.
    /// Store trong bộ nhớ (test, UI test) không xóa gì, lỗi thì throw.
    public static func recreatingIfUnreadable(schema: Schema, configuration: ModelConfiguration) throws -> ModelContainer {
        do {
            return try ModelContainer(for: schema, configurations: configuration)
        } catch  where !configuration.isStoredInMemoryOnly {
            try? FileManager.default.removeItem(at: configuration.url)
            return try ModelContainer(for: schema, configurations: configuration)
        }
    }
}
