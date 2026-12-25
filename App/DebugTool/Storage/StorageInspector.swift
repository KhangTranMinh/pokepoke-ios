import Foundation
import Security

struct StorageItem: Identifiable, Equatable {
    var id: String { key }
    let key: String
    let value: String
}

struct FileItem: Identifiable, Equatable {
    var id: URL { url }
    let url: URL
    let path: String  // "<thư mục gốc>/<đường dẫn con>", vd. "Application Support/default.store"
    let size: Int
}

/// Đọc dữ liệu cục bộ của app để xem (chỉ đọc, không sửa).
enum StorageInspector {
    /// `UserDefaults.standard.persistentDomain(forName: bundleId)`: chỉ khóa của app, không lẫn khóa hệ thống.
    static func userDefaults(_ domain: [String: Any]?) -> [StorageItem] {
        (domain ?? [:])
            .map { StorageItem(key: $0.key, value: ($0.value as? String) ?? String(describing: $0.value)) }
            .sorted { $0.key < $1.key }
    }

    /// Mọi generic password của `service`. Lỗi / không có → [].
    static func keychain(service: String) -> [StorageItem] {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecReturnAttributes as String: true,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitAll,
        ]
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
            let items = result as? [[String: Any]]
        else { return [] }
        return items.compactMap { item in
            guard let account = item[kSecAttrAccount as String] as? String else { return nil }
            let value = (item[kSecValueData as String] as? Data).flatMap { String(data: $0, encoding: .utf8) } ?? ""
            return StorageItem(key: account, value: value)
        }
        .sorted { $0.key < $1.key }
    }

    /// File thường trong các thư mục gốc (đệ quy), sắp theo đường dẫn.
    static func files(in roots: [URL], fileManager: FileManager = .default) -> [FileItem] {
        var items: [FileItem] = []
        for root in roots {
            let base = root.resolvingSymlinksInPath().standardizedFileURL.path
            guard let enumerator = fileManager.enumerator(at: root, includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey]) else {
                continue
            }
            for case let url as URL in enumerator {
                guard let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]),
                    values.isRegularFile == true
                else { continue }
                let full = url.resolvingSymlinksInPath().standardizedFileURL.path
                let relative = full.hasPrefix(base) ? String(full.dropFirst(base.count)) : "/" + url.lastPathComponent
                items.append(FileItem(url: url, path: root.lastPathComponent + relative, size: values.fileSize ?? 0))
            }
        }
        return items.sorted { $0.path < $1.path }
    }

    static func preview(_ url: URL) -> String {
        guard let data = try? Data(contentsOf: url) else { return "<cannot read>" }
        return DebugText.pretty(data)
    }
}
