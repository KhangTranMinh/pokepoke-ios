import Foundation
import InAppMessageDomain

/// docs backend. Thiếu field, sai kiểu, template lạ → `model` nil (bỏ qua tin, không hỏng cả danh sách).
struct InAppMessageDTO: Decodable {
    let model: InAppMessage?

    private enum CodingKeys: String, CodingKey {
        case id, template, title, body, imageUrl, buttonText, link, expiresAt
    }

    init(from decoder: any Decoder) throws {
        guard let values = try? decoder.container(keyedBy: CodingKeys.self),
            let id = try? values.decode(String.self, forKey: .id),
            let template = (try? values.decode(String.self, forKey: .template)).flatMap(InAppMessageTemplate.init(rawValue:)),
            let title = try? values.decode(String.self, forKey: .title),
            let body = try? values.decode(String.self, forKey: .body),
            let buttonText = try? values.decode(String.self, forKey: .buttonText),
            let expiresAt = try? values.decode(Date.self, forKey: .expiresAt),
            !id.isEmpty, !title.isEmpty, !buttonText.isEmpty
        else {
            model = nil
            return
        }
        let image = (try? values.decodeIfPresent(String.self, forKey: .imageUrl)).flatMap { $0 }
        let link = (try? values.decodeIfPresent(String.self, forKey: .link)).flatMap { $0 }
        model = InAppMessage(
            id: id, template: template, title: title, body: body,
            imageURL: image.flatMap(URL.init(string:)).flatMap { $0.scheme == "https" ? $0 : nil },
            buttonText: buttonText, link: link, expiresAt: expiresAt)
    }
}
