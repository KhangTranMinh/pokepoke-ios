import SwiftUI

/// Debug menu. Chỉ tiếng Anh, mọi text dùng `Text(verbatim:)` (không qua Localizable — debug tool không có ở Prod).
struct DebugMenuView: View {
    let context: DebugContext
    let log: NetworkLog
    let close: () -> Void
    let openURL: (URL) -> Void
    let openRewardsTrial: () -> Void

    var body: some View {
        NavigationStack {
            List {
                Section {
                    DebugRow(title: "Environment", value: context.config.envName)
                    DebugRow(title: "Version", value: "\(context.config.appVersion) (\(context.config.buildNumber))")
                    DebugRow(title: "Base URL", value: context.config.baseURL.absoluteString)
                    DebugRow(title: "Bundle ID", value: context.bundleIdentifier)
                    DebugRow(title: "Deeplink scheme", value: context.config.deeplinkScheme)
                } header: {
                    Text(verbatim: "App")
                }

                Section {
                    NavigationLink {
                        NetworkLogView(log: log)
                    } label: {
                        Label {
                            Text(verbatim: "Network log (\(log.entries.count))")
                        } icon: {
                            Image(systemName: "network")
                        }
                    }
                    .accessibilityIdentifier("debugtool_network")
                    NavigationLink {
                        StorageView(context: context)
                    } label: {
                        Label {
                            Text(verbatim: "Storage")
                        } icon: {
                            Image(systemName: "externaldrive")
                        }
                    }
                    .accessibilityIdentifier("debugtool_storage")
                    NavigationLink {
                        FeatureFlagsView(flags: context.featureFlags)
                    } label: {
                        Label {
                            Text(verbatim: "Feature flags")
                        } icon: {
                            Image(systemName: "flag")
                        }
                    }
                    .accessibilityIdentifier("debugtool_flags")
                    NavigationLink {
                        DeeplinkTesterView(scheme: context.config.deeplinkScheme, open: openURL)
                    } label: {
                        Label {
                            Text(verbatim: "Deeplink tester")
                        } icon: {
                            Image(systemName: "link")
                        }
                    }
                    .accessibilityIdentifier("debugtool_deeplink")
                    NavigationLink {
                        NotificationTesterView(askPermission: context.askNotificationPermission)
                    } label: {
                        Label {
                            Text(verbatim: "Notification")
                        } icon: {
                            Image(systemName: "bell")
                        }
                    }
                    .accessibilityIdentifier("debugtool_notification")
                    Button(action: openRewardsTrial) {
                        Label {
                            Text(verbatim: "Rewards trial (CMP)")
                        } icon: {
                            Image(systemName: "gift")
                        }
                    }
                    .accessibilityIdentifier("debugtool_rewards")
                } header: {
                    Text(verbatim: "Tools")
                } footer: {
                    Text(verbatim: "Long-press the bug to hide it until the next launch.")
                }
            }
            .navigationTitle(Text(verbatim: "Debug tool"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(action: close) { Text(verbatim: "Close") }.accessibilityIdentifier("debugtool_close")
                }
            }
        }
    }
}

struct DebugRow: View {
    let title: String
    let value: String
    var body: some View {
        LabeledContent {
            Text(verbatim: value).font(.callout.monospaced()).textSelection(.enabled).multilineTextAlignment(.trailing)
        } label: {
            Text(verbatim: title)
        }
    }
}

/// Mở URL qua đúng đường của `.onOpenURL` (`AppContainer.open`), không cần `simctl openurl`.
struct DeeplinkTesterView: View {
    let scheme: String
    let open: (URL) -> Void
    @State private var text: String

    init(scheme: String, open: @escaping (URL) -> Void) {
        self.scheme = scheme
        self.open = open
        _text = State(initialValue: "\(scheme)://pokemon/25")
    }

    private var samples: [String] {
        [
            "home", "explore", "quiz", "chat", "favourite", "me", "me/sessions", "me/credit", "pokemon/25", "pokemon/133", "unknown",
        ].map {
            "\(scheme)://\($0)"
        }
    }

    private var url: URL? { URL(string: text.trimmingCharacters(in: .whitespaces)) }

    var body: some View {
        Form {
            Section {
                TextField(text: $text) { Text(verbatim: "URL") }
                    .font(.callout.monospaced())
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                    .accessibilityIdentifier("debugtool_deeplink_field")
                Button {
                    if let url { open(url) }
                } label: {
                    Text(verbatim: "Open")
                }
                .disabled(url == nil)
                .accessibilityIdentifier("debugtool_deeplink_open")
            }
            Section {
                ForEach(samples, id: \.self) { sample in
                    Button {
                        text = sample
                    } label: {
                        Text(verbatim: sample).font(.callout.monospaced())
                    }
                }
            } header: {
                Text(verbatim: "Samples (tap to fill)")
            }
        }
        .navigationTitle(Text(verbatim: "Deeplink tester"))
    }
}
