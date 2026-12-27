import AuthDomain
import Foundation
import Localization
import SwiftUI

private let previewSession = Session(
    userId: "u1", email: "ash@example.com", displayName: "Ash Ketchum",
    loggedInAt: Date(timeIntervalSince1970: 1_766_000_000))

#Preview("Logged in") {
    NavigationStack {
        MeContent(
            session: previewSession, appVersion: "0.1.0 (1)", languageName: "English", isLoggingOut: false,
            login: {}, openSessions: {}, openLanguageSettings: {},
            isConfirmingLogout: .constant(false), logout: {}
        )
        .navigationTitle(L10n.string("me_title"))
    }
}

#Preview("Logged out dark") {
    NavigationStack {
        MeContent(
            session: nil, appVersion: "0.1.0 (1)", languageName: "English", isLoggingOut: false,
            login: {}, openSessions: {}, openLanguageSettings: {},
            isConfirmingLogout: .constant(false), logout: {}
        )
        .navigationTitle(L10n.string("me_title"))
    }
    .preferredColorScheme(.dark)
}
