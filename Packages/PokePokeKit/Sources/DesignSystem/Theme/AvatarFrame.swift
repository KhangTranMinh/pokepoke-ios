/// Khung avatar đóng gói trong app (docs backend). Id server gửi mà không có ở đây → không khung.
public nonisolated enum AvatarFrame: String, CaseIterable, Sendable {
    case basic, gold

    public init?(id: String?) {
        guard let id, let frame = AvatarFrame(rawValue: id) else { return nil }
        self = frame
    }

    /// Màu vòng khung (gradient từ góc trên trái), giống nhau ở light / dark. Bảng ở docs/screens.md.
    public var hexColors: [UInt32] {
        switch self {
        case .basic: [0x7C93B8, 0x3D5A80]
        case .gold: [0xF7D36A, 0xB8860B, 0xF7D36A]
        }
    }
}
