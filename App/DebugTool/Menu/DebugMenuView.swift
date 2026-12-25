import SwiftUI

/// Debug menu. Chỉ tiếng Anh, mọi text dùng `Text(verbatim:)` (không qua Localizable — debug tool không có ở Prod).
struct DebugMenuView: View {
    let context: DebugContext
    let log: NetworkLog
    let close: () -> Void
    let openURL: (URL) -> Void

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
