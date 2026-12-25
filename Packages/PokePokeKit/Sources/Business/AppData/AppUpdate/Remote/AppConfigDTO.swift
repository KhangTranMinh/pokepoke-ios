import Foundation

struct AppConfigDTO: Decodable {
    let minVersion: String
    let latestVersion: String?
    let updateUrl: String?
}
