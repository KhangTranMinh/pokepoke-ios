import Foundation
import SwiftData
import Testing

@testable import Storage

@Model
private final class Number {
    var value: Int
    init(_ value: Int) { self.value = value }
}

@Model
private final class Word {
    var value: String
    init(_ value: String) { self.value = value }
}

@Test("adding a table keeps the data of the existing store")
func addingTableKeepsData() throws {
    let url = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).store")
    defer { try? FileManager.default.removeItem(at: url) }
    do {
        let old = Schema([Number.self])
        let container = try ModelContainer.recreatingIfUnreadable(
            schema: old, configuration: ModelConfiguration(schema: old, url: url))
        let context = ModelContext(container)
        context.insert(Number(60))
        try context.save()
    }
    let new = Schema([Number.self, Word.self])
    let container = try ModelContainer.recreatingIfUnreadable(
        schema: new, configuration: ModelConfiguration(schema: new, url: url))
    let context = ModelContext(container)
    #expect(try context.fetch(FetchDescriptor<Number>()).map(\.value) == [60])
    #expect(try context.fetchCount(FetchDescriptor<Word>()) == 0)
}
