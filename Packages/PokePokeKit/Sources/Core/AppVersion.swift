/// Phiên bản app để so với `minVersion` / `latestVersion` của server (api.md §12.2): `MAJOR.MINOR.PATCH`,
/// được thêm `-hậu_tố` / `+build`, tối đa 64 ký tự. So từng số (1.10.0 > 1.9.0), bỏ qua hậu tố.
public struct AppVersion: Sendable, Equatable, Comparable {
    public let major: Int
    public let minor: Int
    public let patch: Int

    /// Sai định dạng → nil (không chặn gì).
    public init?(_ text: String) {
        guard text.count <= 64 else { return nil }
        let core = text.prefix { $0 != "-" && $0 != "+" }
        let parts = core.split(separator: ".", omittingEmptySubsequences: false)
        let numbers = parts.compactMap { part in part.allSatisfy { $0.isASCII && $0.isNumber } ? Int(part) : nil }
        guard parts.count == 3, numbers.count == 3 else { return nil }
        (major, minor, patch) = (numbers[0], numbers[1], numbers[2])
    }

    public static func < (lhs: AppVersion, rhs: AppVersion) -> Bool {
        (lhs.major, lhs.minor, lhs.patch) < (rhs.major, rhs.minor, rhs.patch)
    }
}
