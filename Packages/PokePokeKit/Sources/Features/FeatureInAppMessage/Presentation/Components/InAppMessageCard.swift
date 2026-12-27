import DesignSystem
import InAppMessageDomain
import Localization
import SwiftUI
import UIKit

struct InAppMessageCard: View {
    let presented: PresentedInAppMessage
    let imageHeight: CGFloat
    let click: () -> Void
    let dismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 8) {
                Text(verbatim: presented.message.title).font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
                Button(action: dismiss) {
                    Image(systemName: "xmark.circle.fill").font(.title2).foregroundStyle(.secondary)
                        .frame(minWidth: 44, minHeight: 44, alignment: .topTrailing)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L10n.string("inappmessage_close"))
                .accessibilityIdentifier("inappmessage_close")
            }
            // Ảnh chỉ trang trí: nội dung nằm ở chữ.
            if let image = presented.imageData.flatMap(UIImage.init(data:)) {
                Image(uiImage: image)
                    .resizable().scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: imageHeight)
                    .accessibilityHidden(true)
            }
            if !presented.message.body.isEmpty {
                // Không cắt chữ: không đủ chỗ thì `ViewThatFits` ở ngoài chuyển sang cuộn.
                Text(verbatim: presented.message.body).fixedSize(horizontal: false, vertical: true)
            }
            Button(action: click) {
                Text(verbatim: presented.message.buttonText).frame(maxWidth: .infinity)
            }
            .pokeProminentButton()
            .controlSize(.large)
            .accessibilityIdentifier("inappmessage_button")
        }
        .padding(16)
    }
}
