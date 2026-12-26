import AnalyticsDomain
import Foundation
import SwiftData

@ModelActor
actor EventCache {
    func add(_ event: UsageEvent, capacity: Int) async throws {
        var newest = FetchDescriptor<CachedEvent>(sortBy: [SortDescriptor(\.order, order: .reverse)])
        newest.fetchLimit = 1
        let order = (try modelContext.fetch(newest).first?.order ?? 0) + 1
        modelContext.insert(CachedEvent(event, order: order))
        let extra = try modelContext.fetchCount(FetchDescriptor<CachedEvent>()) - capacity
        if extra > 0 {
            var oldest = FetchDescriptor<CachedEvent>(sortBy: [SortDescriptor(\.order)])
            oldest.fetchLimit = extra
            for row in try modelContext.fetch(oldest) { modelContext.delete(row) }
        }
        try modelContext.save()
    }

    func all() async throws -> [UsageEvent] {
        try modelContext.fetch(FetchDescriptor<CachedEvent>(sortBy: [SortDescriptor(\.order)])).compactMap(\.model)
    }

    func delete(ids: [String]) async throws {
        try modelContext.delete(model: CachedEvent.self, where: #Predicate { ids.contains($0.id) })
        try modelContext.save()
    }

    func clear() async throws {
        try modelContext.delete(model: CachedEvent.self)
        try modelContext.save()
    }
}
