import Foundation
import Networking
import ServerRules

/// `HTTPClient` với luật lỗi thật của server trên transport giả, cho test tầng Data.
public func makeBackendClient(_ transport: FakeTransport) throws -> HTTPClient {
    HTTPClient(
        baseURL: URL(string: "https://dev.pokepoke-khang.duckdns.org/") ?? URL(fileURLWithPath: "/"), transport: transport,
        headers: { [:] }, token: { nil }, onUnauthorized: { _ in }, errorRules: serverErrorRules())
}

/// Luật lỗi của server, cho test tự dựng `HTTPClient`: chỉ `ServerRules`, `AppShell` và `TestSupport` biết module này.
public func serverErrorRules(
    onUpdateRequired: @escaping @Sendable (_ updateUrl: String?) async -> Void = { _ in },
    onFeatureDisabled: @escaping @Sendable (_ key: String?) async -> Void = { _ in },
    onInAppMessagePending: @escaping @Sendable () async -> Void = {}
) -> HTTPErrorRules {
    .server(onUpdateRequired: onUpdateRequired, onFeatureDisabled: onFeatureDisabled, onInAppMessagePending: onInAppMessagePending)
}

/// Header chung mọi request (`ClientHeaders`).
public func serverHeaders(
    language: String, deviceName: String, appVersion: String, installationId: String, sessionId: String? = nil
) -> [String: String] {
    ClientHeaders.make(
        language: language, deviceName: deviceName, appVersion: appVersion, installationId: installationId,
        sessionId: sessionId)
}
