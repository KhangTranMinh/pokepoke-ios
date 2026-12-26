import Foundation

struct LoginResultDTO: Decodable, Sendable { let status: String; let session: SessionTokensDTO?; let user: UserDTO? }
