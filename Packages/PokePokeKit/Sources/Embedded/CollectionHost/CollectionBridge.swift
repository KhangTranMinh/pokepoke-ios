import Foundation
import Networking
import PokePokeCollection
import Types

/// `CollectionHostApi` của trang Flutter (`pokepoke-crossplatform/docs/host-api.md`, "Trang Flutter") qua `HTTPClient`:
/// có Bearer, refresh, header như mọi request của app; trang chỉ nhận mã trạng thái và body, không bao giờ nhận token.
///
/// Trang đóng thì thư viện huỷ `Task` đang gọi `send`, `HTTPClient` huỷ theo request.
public struct CollectionBridge: CollectionHostApi {
    private let client: HTTPClient

    public init(client: HTTPClient) {
        self.client = client
    }

    public func send(method: String, path: String, body: String?) async throws -> CollectionHostResponse {
        // Đúng một đường dẫn (api.md §18.4): không query, không "/" đầu, không body.
        guard method == HTTPMethod.get.rawValue, path == "v1/me/rewards", body == nil else {
            throw CollectionNotAllowedError()
        }
        do throws(AppError) {
            let response = try await client.sendRaw(HTTPRequest(.get, path))
            let body = response.body.isEmpty ? nil : String(data: response.body, encoding: .utf8)
            return CollectionHostResponse(status: response.status, body: body)
        } catch .cancelled {
            throw CancellationError()
        } catch .noConnection {
            throw CollectionNetworkError()
        } catch .server(let status, _) {
            return CollectionHostResponse(status: status, body: nil)  // refresh token lỗi 429 / 5xx
        } catch {
            throw error
        }
    }
}

/// Trang gọi ngoài danh sách cho phép: thư viện trả cho trang lỗi chung.
struct CollectionNotAllowedError: Error {}
