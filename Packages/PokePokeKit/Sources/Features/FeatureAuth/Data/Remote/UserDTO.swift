import Foundation

// JSON của backend (docs backend). Tên field y hệt JSON. Field không dùng bỏ qua.

struct UserDTO: Decodable, Sendable { let id: String; let email: String; let displayName: String }
