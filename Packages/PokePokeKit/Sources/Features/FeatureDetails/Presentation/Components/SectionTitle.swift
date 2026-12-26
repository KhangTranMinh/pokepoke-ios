import Localization
import SwiftUI

struct SectionTitle: View {
    let key: String
    init(_ key: String) { self.key = key }
    var body: some View { Text(L10n.string(key)).font(.headline) }
}
