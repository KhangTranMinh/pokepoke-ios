import InAppMessageDomain
import SwiftUI

private func sample(_ template: InAppMessageTemplate) -> PresentedInAppMessage {
    PresentedInAppMessage(
        message: InAppMessage(
            id: "1", template: template, title: "Hết credit rồi", body: "Chơi quiz để kiếm thêm nhé.",
            buttonText: "Chơi quiz", link: "quiz", expiresAt: .distantFuture),
        imageData: nil)
}

#Preview("Popup") { InAppMessageView(presented: sample(.popup), click: {}, dismiss: {}) }
#Preview("Banner large text dark") {
    InAppMessageView(presented: sample(.banner), click: {}, dismiss: {})
        .preferredColorScheme(.dark).dynamicTypeSize(.accessibility3)
}
