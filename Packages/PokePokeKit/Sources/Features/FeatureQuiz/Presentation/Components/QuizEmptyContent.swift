import Localization
import SwiftUI

struct QuizEmptyContent: View {
    var body: some View {
        ScrollView {
            ContentUnavailableView(
                L10n.string("quiz_no_quiz_title"), systemImage: "questionmark.circle",
                description: Text(L10n.string("quiz_no_quiz_text"))
            )
            .containerRelativeFrame(.vertical)
        }
    }
}
