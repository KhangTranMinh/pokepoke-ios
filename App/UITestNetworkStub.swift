import Foundation
import Networking

/// Backend giả cho UI test (plan.md §9: UI test không gọi mạng thật). Chỉ bật khi app chạy với
/// launch argument `-uitest-stub-network` trong bản Debug; bản Release không có code giả.
enum UITestNetworkStub {
    static let argument = "-uitest-stub-network"
    /// Giả cổng phiên bản: app-config trả `minVersion` cao hơn app đang chạy.
    static let updateRequiredArgument = "-uitest-update-required"
    /// app-config trả `latestVersion` cao hơn app đang chạy.
    static let updateAvailableArgument = "-uitest-update-available"

    @MainActor
    static func wrap(_ transport: any HTTPTransport) -> any HTTPTransport {
        #if DEBUG
            if ProcessInfo.processInfo.arguments.contains(argument) { return StubTransport() }
        #endif
        return transport
    }
}

#if DEBUG
    /// 60 Pokémon (id 1...60): `GET v1/pokemon` phân trang theo offset / limit; `GET v1/pokemon/search`:
    /// "pikahcu" / "pikachu" → Pikachu, chữ khác → rỗng. `POST v1/heartbeat` → 204. Request khác → 404. Ảnh trỏ localhost → lỗi ngay,
    /// card hiện ảnh giữ chỗ (không ra mạng).
    struct StubTransport: HTTPTransport {
        static let total = 60
        static let names = [1: "bulbasaur", 4: "charmander", 7: "squirtle", 25: "pikachu"]

        func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
            let url = request.url ?? URL(fileURLWithPath: "/")
            let query = Dictionary(
                (URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []).map { ($0.name, $0.value ?? "") },
                uniquingKeysWith: { first, _ in first }
            )
            let body: String
            let status: Int
            if url.path.hasSuffix("/v1/app-config") {
                let arguments = ProcessInfo.processInfo.arguments
                let minVersion = arguments.contains(UITestNetworkStub.updateRequiredArgument) ? "999.0.0" : "0.0.0"
                let latest = arguments.contains(UITestNetworkStub.updateAvailableArgument) ? #""999.0.0""# : "null"
                body =
                    #"{"platform":"ios","minVersion":"\#(minVersion)","latestVersion":\#(latest),"updateUrl":"https://example.com/app"}"#
                status = 200
            } else if url.path.hasSuffix("/v1/pokemon") {
                let offset = Int(query["offset"] ?? "") ?? 0
                let limit = Int(query["limit"] ?? "") ?? 20
                let ids = offset < Self.total ? Array((offset + 1)...min(offset + limit, Self.total)) : []
                body = #"{"offset":\#(offset),"limit":\#(limit),"total":\#(Self.total),"items":[\#(Self.items(ids))]}"#
                status = 200
            } else if url.path.hasSuffix("/v1/pokemon/search") {
                let ids = ["pikahcu", "pikachu"].contains(query["q"] ?? "") ? [25] : []
                body = #"{"query":"\#(query["q"] ?? "")","items":[\#(Self.items(ids))]}"#
                status = 200
            } else if url.path.hasSuffix("/v1/heartbeat") {
                body = ""
                status = 204
            } else {
                body = #"{"error":{"code":"not_found","message":"stub"}}"#
                status = 404
            }
            guard
                let response = HTTPURLResponse(
                    url: url, statusCode: status, httpVersion: "HTTP/1.1",
                    headerFields: ["Content-Type": "application/json"])
            else {
                throw URLError(.badServerResponse)
            }
            return (Data(body.utf8), response)
        }

        private static func items(_ ids: [Int]) -> String {
            ids.map { id in
                let name = names[id] ?? "pokemon-\(id)"
                return
                    #"{"id":\#(id),"name":"\#(name)","imageUrl":"http://127.0.0.1:9/\#(id).png","thumbnailUrl":"http://127.0.0.1:9/\#(id).png","types":["normal"]}"#
            }.joined(separator: ",")
        }
    }
#endif
