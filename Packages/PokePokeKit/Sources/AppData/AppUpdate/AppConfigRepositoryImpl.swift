import Core
import Domain
import Foundation
import Networking

/// Phiên bản tối thiểu / mới nhất (api.md §12.1). Không cache: hỏi lại mỗi lần mở app.
public struct AppConfigRepositoryImpl: AppConfigRepository {
    struct DTO: Decodable {
        let minVersion: String
        let latestVersion: String?
        let updateUrl: String?
    }

    private let client: HTTPClient

    public init(client: HTTPClient) { self.client = client }

    public func updateInfo() async throws(AppError) -> AppUpdateInfo {
        let dto = try await client.send(
            HTTPRequest(.get, "v1/app-config", query: [URLQueryItem(name: "platform", value: "ios")], sendsToken: false),
            as: DTO.self)
        return AppUpdateInfo(
            minVersion: dto.minVersion, latestVersion: dto.latestVersion, updateURL: UpdateURL.parse(dto.updateUrl))
    }
}
