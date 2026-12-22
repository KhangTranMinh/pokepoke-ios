import Core
import DesignSystem
import Domain
import Localization
import SwiftUI

public struct SessionsView: View {
    @Bindable var viewModel: SessionsViewModel

    public init(viewModel: SessionsViewModel) { self.viewModel = viewModel }

    public var body: some View {
        content
            .navigationTitle(L10n.string("profile_sessions_title"))
            .task { await viewModel.load() }
            .errorAlert($viewModel.error)
            .alert(
                L10n.string("profile_sessions_revoke_title", viewModel.confirming.map(sessionName) ?? ""),
                isPresented: Binding(get: { viewModel.confirming != nil }, set: { if !$0 { viewModel.confirming = nil } }),
                presenting: viewModel.confirming
            ) { device in
                Button(L10n.string("profile_logout"), role: .destructive) { Task { await viewModel.revoke(device) } }
                Button(L10n.string("designsystem_cancel"), role: .cancel) {}
            } message: { device in
                Text(L10n.string("profile_sessions_revoke_message", sessionName(device)))
            }
    }

    @ViewBuilder private var content: some View {
        switch viewModel.phase {
        case .loading:
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed(let error):
            ErrorView(error: error) { Task { await viewModel.load() } }
        case .loaded(let devices):
            if devices.isEmpty {
                ScrollView {
                    ContentUnavailableView(L10n.string("profile_sessions_empty"), systemImage: "iphone.slash")
                        .containerRelativeFrame(.vertical)
                }
                .refreshable { await viewModel.load() }
            } else {
                SessionsList(
                    devices: devices, revokingId: viewModel.revokingId,
                    onRevoke: { viewModel.confirming = $0 }
                )
                .refreshable { await viewModel.load() }
            }
        }
    }
}

func sessionName(_ device: DeviceSession) -> String {
    device.deviceName.isEmpty ? L10n.string("profile_sessions_unknown_device") : device.deviceName
}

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

private let previewDevices = [
    DeviceSession(
        id: "a", deviceName: "iPhone 18 Pro (Simulator)", createdAt: Date(timeIntervalSince1970: 1_766_000_000),
        lastUsedAt: Date(timeIntervalSince1970: 1_766_100_000), isCurrent: true),
    DeviceSession(
        id: "b", deviceName: "", createdAt: Date(timeIntervalSince1970: 1_765_000_000),
        lastUsedAt: Date(timeIntervalSince1970: 1_765_500_000), isCurrent: false),
]

#Preview("Sessions") { NavigationStack { SessionsList(devices: previewDevices, revokingId: nil, onRevoke: { _ in }) } }
#Preview("Sessions revoking dark") {
    NavigationStack { SessionsList(devices: previewDevices, revokingId: "b", onRevoke: { _ in }) }.preferredColorScheme(.dark)
}
