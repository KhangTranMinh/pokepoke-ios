import Foundation
import Networking
import PokemonDomain
import SwiftData
import Types
import os

/// Mạng trước, cache sau (offline-first). Ghi cache lỗi → chỉ log, vẫn trả dữ liệu mạng.
public struct PokemonRepositoryImpl: PokemonRepository {
    private let client: HTTPClient
    private let cache: PokemonCache
    private let log = Logger(subsystem: "pokepoke", category: "PokemonRepository")

    public init(client: HTTPClient, container: ModelContainer) {
        self.client = client
        cache = PokemonCache(modelContainer: container)
    }

    public func page(offset: Int) async throws(AppError) -> PokemonPage {
        let request = HTTPRequest(
            .get, "v1/pokemon",
            query: [
                URLQueryItem(name: "offset", value: String(offset)),
                URLQueryItem(name: "limit", value: String(pokemonPageSize)),
            ])
        do throws(AppError) {
            let dto = try await client.send(request, as: PokemonListDTO.self)
            let items = dto.items.map(\.model)
            do { try await cache.savePage(offset: offset, items: items, total: dto.total) } catch { log.error("savePage: \(error)") }
            return PokemonPage(items: items, isOffline: false, endReached: items.isEmpty || offset + items.count >= dto.total)
        } catch .noConnection {
            let cached = (try? await cache.page(offset: offset, limit: pokemonPageSize)) ?? []
            guard !cached.isEmpty else { throw .noConnection }
            let total = (try? await cache.total()) ?? nil
            return PokemonPage(items: cached, isOffline: true, endReached: total.map { offset + cached.count >= $0 } ?? false)
        }
    }

    public func search(_ query: String) async throws(AppError) -> SearchOutcome {
        let normalized = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !normalized.isEmpty else { return .notFound }
        let request = HTTPRequest(
            .get, "v1/pokemon/search",
            query: [
                URLQueryItem(name: "q", value: normalized),
                URLQueryItem(name: "limit", value: String(pokemonSearchLimit)),
            ])
        do throws(AppError) {
            let items = try await client.send(request, as: PokemonSearchDTO.self).items.map(\.model)
            do { try await cache.saveSummaries(items) } catch { log.error("saveSummaries: \(error)") }
            return items.isEmpty ? .notFound : .found(items, isOffline: false)
        } catch .server(status: 400, code: "invalid_parameter") {
            return .notFound
        } catch .noConnection {
            let cached = (try? await cache.search(normalized, limit: pokemonSearchLimit)) ?? []
            guard !cached.isEmpty else { throw .noConnection }
            return .found(cached, isOffline: true)
        }
    }

    public func detail(id: Int) async throws(AppError) -> Snapshot<PokemonDetail> {
        do throws(AppError) {
            let detail = try await client.send(HTTPRequest(.get, "v1/pokemon/\(id)"), as: PokemonDetailDTO.self).model
            do { try await cache.saveDetail(detail) } catch { log.error("saveDetail: \(error)") }
            return Snapshot(detail, isOffline: false)
        } catch .noConnection {
            guard let cached = (try? await cache.detail(id: id)) ?? nil else { throw .noConnection }
            return Snapshot(cached, isOffline: true)
        }
    }
}
