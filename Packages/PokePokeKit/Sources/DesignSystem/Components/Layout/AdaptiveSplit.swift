import Localization
import SwiftUI

/// iPhone (compact): một NavigationStack. iPad (regular): NavigationSplitView — cột trái là `root`,
/// cột phải là `path[0]` (vd. Details) và các phần tử sau đó push trong cột phải.
/// Cùng một `path` cho cả hai kiểu → xoay máy / đổi kích thước cửa sổ iPad không mất vị trí.
public struct AdaptiveSplit<Item: Hashable, Root: View, Destination: View>: View {
    @Binding var path: [Item]
    let placeholderKey: String
    let root: () -> Root
    let destination: (Item) -> Destination
    @Environment(\.horizontalSizeClass) private var sizeClass

    public init(
        path: Binding<[Item]>, placeholderKey: String, @ViewBuilder root: @escaping () -> Root,
        @ViewBuilder destination: @escaping (Item) -> Destination
    ) {
        _path = path
        self.placeholderKey = placeholderKey
        self.root = root
        self.destination = destination
    }

    public var body: some View {
        if sizeClass == .regular {
            NavigationSplitView {
                root().navigationSplitViewColumnWidth(min: 340, ideal: 420, max: 520)  // đủ 2 cột card
            } detail: {
                if let first = path.first {
                    NavigationStack(path: Binding(get: { Array(path.dropFirst()) }, set: { path = [first] + $0 })) {
                        destination(first).navigationDestination(for: Item.self) { destination($0) }
                    }
                    .id(first)  // chọn Pokémon khác → stack mới
                } else {
                    ContentUnavailableView(L10n.string(placeholderKey), systemImage: "circle.circle")
                }
            }
        } else {
            NavigationStack(path: $path) {
                root().navigationDestination(for: Item.self) { destination($0) }
            }
        }
    }
}
