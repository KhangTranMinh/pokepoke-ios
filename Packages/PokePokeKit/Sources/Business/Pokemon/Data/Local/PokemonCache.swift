import Foundation
import PokemonDomain
import SwiftData

/// Đọc / ghi cache Pokémon trên một ModelContext riêng (@ModelActor = actor có context của nó).
@ModelActor
actor PokemonCache {
    private static let totalKey = "pokemon.total"

    /// Lưu một trang: gán vị trí offset + i; vị trí đó đang thuộc Pokémon khác → bỏ vị trí của Pokémon kia.
    func savePage(offset: Int, items: [PokemonSummary], total: Int) throws {
        let positions = offset..<(offset + items.count)
        let lower = positions.lowerBound, upper = positions.upperBound
        let ids = items.map(\.id)
        let stale = try modelContext.fetch(
            FetchDescriptor<CachedPokemon>(
                predicate: #Predicate { $0.position >= lower && $0.position < upper && !ids.contains($0.id) }))
        for row in stale { row.position = -1 }
        for (index, item) in items.enumerated() { upsert(item).position = offset + index }
        try setNumber(total, for: Self.totalKey)
        try modelContext.save()
    }

    /// Các Pokémon ở vị trí offset, offset+1... liên tục (dừng ở chỗ trống đầu tiên), tối đa limit.
    func page(offset: Int, limit: Int) throws -> [PokemonSummary] {
        let upper = offset + limit
        var descriptor = FetchDescriptor<CachedPokemon>(
            predicate: #Predicate { $0.position >= offset && $0.position < upper },
            sortBy: [SortDescriptor(\.position)])
        descriptor.fetchLimit = limit
        var result: [PokemonSummary] = []
        for (index, row) in try modelContext.fetch(descriptor).enumerated() {
            guard row.position == offset + index else { break }
            result.append(row.summary)
        }
        return result
    }

    func total() throws -> Int? {
        let key = Self.totalKey
        return try modelContext.fetch(FetchDescriptor<CacheValue>(predicate: #Predicate { $0.key == key })).first?.number
    }

    func saveSummaries(_ items: [PokemonSummary]) throws {
        for item in items { upsert(item) }
        try modelContext.save()
    }

    /// Tên chứa `query` (đã lowercase), hoặc query là số và bằng id. Sắp theo id.
    func search(_ query: String, limit: Int) throws -> [PokemonSummary] {
        let id = Int(query) ?? -1
        var descriptor = FetchDescriptor<CachedPokemon>(
            predicate: #Predicate { $0.name.contains(query) || $0.id == id },
            sortBy: [SortDescriptor(\.id)])
        descriptor.fetchLimit = limit
        return try modelContext.fetch(descriptor).map(\.summary)
    }

    func saveDetail(_ detail: PokemonDetail) throws {
        upsert(detail.summary).detailData = try JSONEncoder().encode(PokemonDetailRecord(detail))
        try modelContext.save()
    }

    func detail(id: Int) throws -> PokemonDetail? {
        guard let data = try row(id: id)?.detailData else { return nil }
        return try JSONDecoder().decode(PokemonDetailRecord.self, from: data).model
    }

    // MARK: - Helper

    private func row(id: Int) throws -> CachedPokemon? {
        try modelContext.fetch(FetchDescriptor<CachedPokemon>(predicate: #Predicate { $0.id == id })).first
    }

    /// Có rồi → cập nhật tên / ảnh (giữ vị trí + detail); chưa có → thêm.
    @discardableResult
    private func upsert(_ summary: PokemonSummary) -> CachedPokemon {
        if let existing = try? row(id: summary.id) {
            existing.update(summary)
            return existing
        }
        let created = CachedPokemon(summary)
        modelContext.insert(created)
        return created
    }

    private func setNumber(_ number: Int, for key: String) throws {
        if let existing = try modelContext.fetch(FetchDescriptor<CacheValue>(predicate: #Predicate { $0.key == key })).first {
            existing.number = number
        } else {
            modelContext.insert(CacheValue(key: key, number: number))
        }
    }
}
