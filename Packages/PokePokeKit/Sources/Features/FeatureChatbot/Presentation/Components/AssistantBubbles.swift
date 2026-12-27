import ChatbotDomain
import SwiftUI

/// Các bubble của một câu trả lời. `isTyping`: chữ hiện dần, lần lượt từng bubble chữ.
struct AssistantBubbles: View {
    let bubbles: [ChatbotBubble]
    let isTyping: Bool
    let showPokemon: (Int) -> Void
    let finished: () -> Void

    @State private var revealed = 0

    /// Số ký tự của các bubble chữ đứng trước bubble `index`.
    private func offset(_ index: Int) -> Int {
        bubbles.prefix(index).reduce(0) { $0 + Self.typedCount($1) }
    }

    private static func typedCount(_ bubble: ChatbotBubble) -> Int {
        switch bubble {
        case .text(let text), .unknown(let text): text.count
        default: 0
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(bubbles.enumerated()), id: \.offset) { index, bubble in
                ChatbotBubbleView(
                    bubble: bubble, visible: isTyping ? max(0, revealed - offset(index)) : nil,
                    showPokemon: showPokemon)
            }
        }
        .task(id: isTyping) {
            guard isTyping else { return }
            let total = offset(bubbles.count)
            while revealed < total {
                do { try await Task.sleep(for: .milliseconds(20)) } catch { return }
                revealed += 2
            }
            finished()
        }
    }
}
