import AppUpdateDomain
import Foundation
import Networking
import TestSupport
import Testing
import Types

@testable import AppUpdateData

private func repository(_ transport: FakeTransport) throws -> AppConfigRepositoryImpl {
    AppConfigRepositoryImpl(
        client: HTTPClient(
            baseURL: try #require(URL(string: "https://example.com/")), transport: transport,
            headers: { [:] }, token: { "abc" }, onUnauthorized: { _ in }, errorRules: serverErrorRules()))
}

@Test("app-config asks for iOS without a token and reads null fields")
func appConfig() async throws {
    let transport = FakeTransport()
    transport.onSequence(
        "GET v1/app-config",
        [
            .json(status: 200, body: #"{"platform":"ios","minVersion":"0.0.0","latestVersion":null,"updateUrl":null}"#),
            .json(
                status: 200,
                body: #"{"platform":"ios","minVersion":"1.0.0","latestVersion":"1.1.0","updateUrl":"https://example.com/app"}"#),
        ])
    let repository = try repository(transport)
    #expect(try await repository.updateInfo() == AppUpdateInfo(minVersion: "0.0.0", latestVersion: nil, updateURL: nil))
    #expect(
        try await repository.updateInfo()
            == AppUpdateInfo(minVersion: "1.0.0", latestVersion: "1.1.0", updateURL: URL(string: "https://example.com/app")))
    let request = try #require(transport.requests.first)
    #expect(request.url?.query == "platform=ios")
    #expect(request.value(forHTTPHeaderField: "Authorization") == nil)
}
