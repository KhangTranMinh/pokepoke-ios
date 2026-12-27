import SwiftUI

/// Mở URL qua đúng đường của `.onOpenURL` (`LinkOpener.open`), không cần `simctl openurl`.
struct DeeplinkTesterView: View {
    let scheme: String
    let open: (URL) -> Void
    @State private var text: String

    init(scheme: String, open: @escaping (URL) -> Void) {
        self.scheme = scheme
        self.open = open
        _text = State(initialValue: "\(scheme)://pokemon/25")
    }

    private var samples: [String] {
        [
            "home", "explore", "quiz", "rewards", "rewards/cart", "chat", "favourite", "me", "me/sessions", "me/credit", "store",
            "store/subscription",
            "pokemon/25", "pokemon/133", "unknown",
        ].map {
            "\(scheme)://\($0)"
        }
    }

    private var url: URL? { URL(string: text.trimmingCharacters(in: .whitespaces)) }

    var body: some View {
        Form {
            Section {
                TextField(text: $text) { Text(verbatim: "URL") }
                    .font(.callout.monospaced())
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                    .accessibilityIdentifier("debugtool_deeplink_field")
                Button {
                    if let url { open(url) }
                } label: {
                    Text(verbatim: "Open")
                }
                .disabled(url == nil)
                .accessibilityIdentifier("debugtool_deeplink_open")
            }
            Section {
                ForEach(samples, id: \.self) { sample in
                    Button {
                        text = sample
                    } label: {
                        Text(verbatim: sample).font(.callout.monospaced())
                    }
                }
            } header: {
                Text(verbatim: "Samples (tap to fill)")
            }
        }
        .navigationTitle(Text(verbatim: "Deeplink tester"))
    }
}
