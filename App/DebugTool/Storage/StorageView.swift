import SwiftUI

struct StorageView: View {
    let context: DebugContext
    @State private var defaults: [StorageItem] = []
    @State private var keychain: [(service: String, items: [StorageItem])] = []
    @State private var files: [FileItem] = []
    @State private var revealSecrets = false

    var body: some View {
        List {
            Section {
                if defaults.isEmpty { Text(verbatim: "Empty").foregroundStyle(.secondary) }
                ForEach(defaults) { DebugRow(title: $0.key, value: $0.value) }
            } header: {
                Text(verbatim: "UserDefaults")
            }

            ForEach(keychain, id: \.service) { group in
                Section {
                    if group.items.isEmpty { Text(verbatim: "Empty").foregroundStyle(.secondary) }
                    ForEach(group.items) { item in
                        DebugRow(title: item.key, value: revealSecrets ? item.value : DebugText.mask(item.value))
                    }
                } header: {
                    Text(verbatim: "Keychain · \(group.service)")
                }
            }

            Section {
                if files.isEmpty { Text(verbatim: "Empty").foregroundStyle(.secondary) }
                ForEach(files) { file in
                    NavigationLink {
                        ScrollView { CodeText(text: StorageInspector.preview(file.url)).padding() }
                            .navigationTitle(Text(verbatim: file.url.lastPathComponent))
                    } label: {
                        VStack(alignment: .leading) {
                            Text(verbatim: file.path).font(.footnote.monospaced())
                            Text(verbatim: ByteCountFormatter.string(fromByteCount: Int64(file.size), countStyle: .file))
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            } header: {
                Text(verbatim: "Files")
            }
        }
        .navigationTitle(Text(verbatim: "Storage"))
        .toolbar {
            Toggle(isOn: $revealSecrets) { Text(verbatim: "Reveal") }.toggleStyle(.button)
        }
        .refreshable { load() }
        .onAppear { load() }
    }

    private func load() {
        defaults = StorageInspector.userDefaults(UserDefaults.standard.persistentDomain(forName: context.bundleIdentifier))
        keychain = context.keychainServices.map { ($0, StorageInspector.keychain(service: $0)) }
        files = StorageInspector.files(in: context.fileRoots)
    }
}
