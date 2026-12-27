import Foundation
import PokemonDomain
import Types

// Fake repository cho test ViewModel / store. MainActor: test (@MainActor) đặt kết quả rồi gọi, không cần await.
// Method async của class MainActor thỏa được requirement async của protocol Sendable.

@MainActor
public final class FakePokemonRepository: PokemonRepository {
    public var pages: [Int: Result<PokemonPage, AppError>] = [:]  // theo offset; thiếu → .notFound
    public var searchResult: Result<SearchOutcome, AppError> = .success(.notFound)
    public var detailResult: Result<Snapshot<PokemonDetail>, AppError> = .failure(.notFound)
    public private(set) var pageCalls: [Int] = []
    public private(set) var searchCalls: [String] = []

    public nonisolated init() {}

    public func page(offset: Int) async throws(AppError) -> PokemonPage {
        pageCalls.append(offset)
        return try (pages[offset] ?? .failure(.notFound)).get()
    }

    public func search(_ query: String) async throws(AppError) -> SearchOutcome {
        searchCalls.append(query)
        return try searchResult.get()
    }

    public func detail(id: Int) async throws(AppError) -> Snapshot<PokemonDetail> { try detailResult.get() }
}
