import Localization
import Navigation
import SwiftUI

/// iPhone (compact): một NavigationStack. iPad (regular): NavigationSplitView — cột trái là `root`,
/// cột phải là `path[0]` (vd. Details) và các route sau đó push trong cột phải.
/// Cùng một `path` cho cả hai kiểu → xoay máy / đổi kích thước cửa sổ iPad không mất vị trí.
struct AdaptiveSplit<Root: View, Destination: View>: View {
    @Binding var path: [Route]
    let placeholderKey: String
    @ViewBuilder let root: () -> Root
    @ViewBuilder let destination: (Route) -> Destination
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        if sizeClass == .regular {
            NavigationSplitView {
                root().navigationSplitViewColumnWidth(min: 340, ideal: 420, max: 520)  // đủ 2 cột card
            } detail: {
                if let first = path.first {
                    NavigationStack(path: Binding(get: { Array(path.dropFirst()) }, set: { path = [first] + $0 })) {
                        destination(first).navigationDestination(for: Route.self) { destination($0) }
                    }
                    .id(first)  // chọn Pokémon khác → stack mới
                } else {
                    ContentUnavailableView(L10n.string(placeholderKey), systemImage: "circle.circle")
                }
            }
        } else {
            NavigationStack(path: $path) {
                root().navigationDestination(for: Route.self) { destination($0) }
            }
        }
    }
}
