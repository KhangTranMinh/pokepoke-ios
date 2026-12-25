import Foundation
import Networking

extension HTTPErrorRules {
    /// Quy tắc của backend Poke Poke (api.md §7, §12.2, §13.3): body `{"error": {"code", "updateUrl", "feature"}}`.
    /// - onUpdateRequired: request bất kỳ nhận `426 update_required`; không retry, không đăng xuất.
    /// - onFeatureDisabled: request bất kỳ nhận `403 feature_disabled`; `key` = `error.feature`.
    public static func backend(
        onUpdateRequired: @escaping @Sendable (_ updateURL: URL?) async -> Void = { _ in },
        onFeatureDisabled: @escaping @Sendable (_ key: String?) async -> Void = { _ in }
    ) -> HTTPErrorRules {
        HTTPErrorRules(
            code: { BackendErrorBody(body: $0)?.code },
            tokenExpiredCode: "token_expired",
            onError: { response in
                let error = BackendErrorBody(body: response.body)
                if response.status == 426, error?.code == "update_required" {
                    await onUpdateRequired(UpdateURL.parse(error?.updateUrl))
                }
                if response.status == 403, error?.code == "feature_disabled" {
                    await onFeatureDisabled(error?.feature)
                }
            })
    }
}
