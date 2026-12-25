import DesignSystem
import Localization
import SwiftUI

struct QuizDailyLimitContent: View {
    let resetsAt: Date
    let reload: () -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let remaining = max(0, resetsAt.timeIntervalSince(context.date))
            ScrollView {
                ContentUnavailableView {
                    Label(L10n.string("quiz_daily_limit_title"), systemImage: "clock")
                } description: {
                    Text(L10n.string("quiz_daily_limit_text"))
                    Text(L10n.string("quiz_countdown", Self.countdown(remaining)))
                        .font(.title3.bold().monospacedDigit())
                        .accessibilityIdentifier("quiz_countdown")
                } actions: {
                    // Hết đếm ngược mà vẫn ở đây (mất mạng, đồng hồ lệch): tải tay.
                    if remaining <= 0 {
                        Button(L10n.string("quiz_reload"), action: reload).pokeProminentButton()
                    }
                }
                .containerRelativeFrame(.vertical)
            }
        }
    }

    /// "05:00:09".
    nonisolated static func countdown(_ seconds: TimeInterval) -> String {
        Duration.seconds(seconds.rounded(.up))
            .formatted(.time(pattern: .hourMinuteSecond(padHourToLength: 2)))
    }
}
