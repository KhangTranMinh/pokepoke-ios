import AuthDomain
import Localization
import SwiftUI

struct SessionsList: View {
    let devices: [DeviceSession]
    let revokingId: String?
    let onRevoke: (DeviceSession) -> Void

    var body: some View {
        List(devices) { device in
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: sessionName(device)).font(.headline)
                    Text(L10n.string("profile_sessions_last_active", profileDateTime(device.lastUsedAt)))
                        .font(.footnote).foregroundStyle(.secondary)
                    if device.isCurrent {
                        Text(L10n.string("profile_sessions_this_device")).font(.footnote).foregroundStyle(.tint)
                    }
                }
                Spacer()
                if !device.isCurrent {
                    if revokingId == device.id {
                        ProgressView()
                    } else {
                        Button(L10n.string("profile_logout")) { onRevoke(device) }
                            .buttonStyle(.borderless)
                            .accessibilityIdentifier("session_revoke_\(device.id)")
                    }
                }
            }
            .swipeActions {
                if !device.isCurrent {
                    Button(role: .destructive) {
                        onRevoke(device)
                    } label: {
                        Text(L10n.string("profile_logout"))
                    }
                }
            }
            .accessibilityIdentifier("session_row_\(device.id)")
        }
    }
}
