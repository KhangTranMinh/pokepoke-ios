import DesignSystem
import Localization
import SwiftUI

public struct SessionsView: View {
    @State private var viewModel: SessionsViewModel

    public init(viewModel: SessionsViewModel) { _viewModel = State(initialValue: viewModel) }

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
