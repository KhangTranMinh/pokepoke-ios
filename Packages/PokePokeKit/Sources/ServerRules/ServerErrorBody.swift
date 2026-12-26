import Foundation
import Networking

/// Phần `error` trong body lỗi của server; body không đọc được → nil.
struct ServerErrorBody: Decodable {
    let code: String?
    let updateUrl: String?
    let feature: String?

    private struct Envelope: Decodable { let error: ServerErrorBody? }

    init?(body: Data) {
        guard let error = (try? JSONCoding.decoder.decode(Envelope.self, from: body))?.error else { return nil }
        self = error
    }
}
