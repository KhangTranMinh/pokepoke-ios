import DesignSystem
import Localization
import PokemonDomain
import SwiftUI
import Types

struct AvatarGrid: View {
    let items: [PokemonSummary]
    let loadMoreError: AppError?
    let appeared: (PokemonSummary) -> Void
    let retry: () -> Void
    let pick: (Int) -> Void

    var body: some View {
        if items.isEmpty {
            ContentUnavailableView(L10n.string("appearance_no_results"), systemImage: "magnifyingglass")
        } else {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), spacing: 8)], spacing: 8) {
                    ForEach(items, id: \.id) { item in
                        Button {
                            pick(item.id)
                        } label: {
                            VStack {
                                RemoteImage(url: item.thumbnailURL, size: 80)
                                Text(verbatim: PokemonFormat.displayName(item.name))
                                    .font(.footnote).multilineTextAlignment(.center)
                            }
                            .frame(maxWidth: .infinity)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("appearance_avatar_\(item.id)")
                        .onAppear { appeared(item) }
                    }
                }
                .padding(8)
                if loadMoreError != nil {
                    LoadMoreFooter(isLoading: false, error: loadMoreError, retry: retry)
                }
            }
        }
    }
}
