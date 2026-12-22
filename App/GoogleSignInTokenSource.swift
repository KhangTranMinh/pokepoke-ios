import FeatureAuth
import GoogleSignIn
import UIKit

/// Lấy Google ID token bằng GoogleSignIn SDK. clientID = GOOGLE_IOS_CLIENT_ID, serverClientID = GOOGLE_SERVER_CLIENT_ID
/// (Web client ID): SDK gửi serverClientID làm "audience" nên ID token có aud = Web client ID — backend đã chấp nhận.
/// Chưa có GOOGLE_IOS_CLIENT_ID (trước task I10) → luôn `.failed`.
struct GoogleSignInTokenSource: GoogleSignInProviding {
    let isConfigured: Bool

    @MainActor init(clientID: String?, serverClientID: String) {
        isConfigured = clientID != nil
        if let clientID {
            GIDSignIn.sharedInstance.configuration = GIDConfiguration(clientID: clientID, serverClientID: serverClientID)
        }
    }

    /// Không throw. Huỷ → .cancelled; mọi lỗi khác / không có token → .failed.
    @MainActor func idToken() async -> GoogleIdTokenResult {
        guard isConfigured,
            let root = UIApplication.shared.connectedScenes
                .compactMap({ $0 as? UIWindowScene }).first?.keyWindow?.rootViewController
        else { return .failed }
        // Sheet Login đang mở trên root → trình bày từ view controller trên cùng.
        var top = root
        while let presented = top.presentedViewController { top = presented }
        do {
            let result = try await GIDSignIn.sharedInstance.signIn(withPresenting: top)
            guard let token = result.user.idToken?.tokenString else { return .failed }
            return .token(token)
        } catch let error as NSError where error.domain == kGIDSignInErrorDomain && error.code == GIDSignInError.canceled.rawValue {
            return .cancelled
        } catch {
            return .failed
        }
    }

    /// Gọi trong `.onOpenURL` TRƯỚC deeplink: true = URL callback của Google (đã xử lý), false = không phải.
    @MainActor func handle(_ url: URL) -> Bool { GIDSignIn.sharedInstance.handle(url) }
}
