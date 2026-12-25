import Foundation
import Networking

/// Phần `error` trong body lỗi của backend; body không đọc được → nil.
struct BackendErrorBody: Decodable {
    let code: String?
    let updateUrl: String?
    let feature: String?

    private struct Envelope: Decodable { let error: BackendErrorBody? }

    init?(body: Data) {
        guard let error = (try? JSONCoding.decoder.decode(Envelope.self, from: body))?.error else { return nil }
        self = error
    }
}
