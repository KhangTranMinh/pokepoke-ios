import Networking

extension HTTPErrorRules {
    /// Quy tắc của server Poke Poke (api.md §7, §12.2, §13.3): body `{"error": {"code", "updateUrl", "feature"}}`.
    /// - onUpdateRequired: request bất kỳ nhận `426 update_required`; không retry, không đăng xuất. `updateUrl` để nguyên chữ.
    /// - onFeatureDisabled: request bất kỳ nhận `403 feature_disabled`; `key` = `error.feature`.
    /// - onInAppMessagePending: response bất kỳ mang `X-InApp-Pending: 1` (api.md §21.1).
    public static func server(
        onUpdateRequired: @escaping @Sendable (_ updateUrl: String?) async -> Void = { _ in },
        onFeatureDisabled: @escaping @Sendable (_ key: String?) async -> Void = { _ in },
        onInAppMessagePending: @escaping @Sendable () async -> Void = {}
    ) -> HTTPErrorRules {
        HTTPErrorRules(
            code: { ServerErrorBody(body: $0)?.code },
            tokenExpiredCode: "token_expired",
            onError: { response in
                let error = ServerErrorBody(body: response.body)
                if response.status == 426, error?.code == "update_required" {
                    await onUpdateRequired(error?.updateUrl)
                }
                if response.status == 403, error?.code == "feature_disabled" {
                    await onFeatureDisabled(error?.feature)
                }
            },
            onResponse: { response in
                if response.value(forHTTPHeaderField: "X-InApp-Pending") == "1" { await onInAppMessagePending() }
            })
    }
}
