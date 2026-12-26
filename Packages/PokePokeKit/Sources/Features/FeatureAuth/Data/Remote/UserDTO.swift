import Foundation

// JSON của backend (api.md §2–§6). Tên field y hệt JSON. Field không dùng bỏ qua.

struct UserDTO: Decodable, Sendable { let id: String; let email: String; let displayName: String }
