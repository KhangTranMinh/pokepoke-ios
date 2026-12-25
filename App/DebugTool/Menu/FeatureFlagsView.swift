import Domain
import SharedState
import SwiftUI
import Types

/// Xem cờ tính năng và ép bật / tắt trên máy này. Server vẫn tự kiểm khi gọi API.
struct FeatureFlagsView: View {
    let flags: FeatureFlagsStore

    var body: some View {
        List {
            Section {
                ForEach(AppFeature.allCases, id: \.self) { feature in
                    Picker(selection: forced(feature)) {
                        Text(verbatim: "Server (\(flags.serverValue(feature) ? "on" : "off"))").tag(Bool?.none)
                        Text(verbatim: "Force on").tag(Bool?.some(true))
                        Text(verbatim: "Force off").tag(Bool?.some(false))
                    } label: {
                        Text(verbatim: feature.rawValue).font(.callout.monospaced())
                    }
                    .accessibilityIdentifier("debugtool_flag_\(feature.rawValue)")
                }
            } footer: {
                Text(verbatim: "Forced values are kept on this device. The server still checks its own flags.")
            }
            Section {
                Button {
                    flags.reload()
                } label: {
                    Text(verbatim: "Reload from server")
                }
            }
        }
        .navigationTitle(Text(verbatim: "Feature flags"))
    }

    private func forced(_ feature: AppFeature) -> Binding<Bool?> {
        Binding(get: { flags.forcedValue(for: feature) }, set: { flags.setOverride($0, for: feature) })
    }
}
