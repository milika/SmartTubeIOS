import SmartTubeIOSCore
import SwiftUI

#if !os(tvOS)
// MARK: - ShortsMosaic

/// Up to four Shorts as one tile between the videos of a feed: two by two, or side by side
/// on a wide screen. Only the outer corners of the tile are rounded.
struct ShortsMosaic: View {
    let shorts: [Video]
    let onSelect: (Video) -> Void

    @Environment(\.isLandscapeLayout) private var isLandscapeLayout
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif

    private let gap: CGFloat = 8
    private let cornerRadius: CGFloat = 14
    /// Shorter than the 9:16 thumbnails, which lose a little at the top and bottom.
    private let cardAspectRatio: CGFloat = 2 / 3

    private var columns: Int {
        #if os(iOS)
        if horizontalSizeClass == .regular { return 4 }
        #endif
        return isLandscapeLayout ? 4 : 2
    }

    var body: some View {
        VStack(spacing: gap) {
            ForEach(Array(stride(from: 0, to: shorts.count, by: columns)), id: \.self) { start in
                HStack(spacing: gap) {
                    ForEach(start..<(start + columns), id: \.self) { index in
                        cell(index)
                    }
                }
            }
        }
    }

    private func cell(_ index: Int) -> some View {
        Color.clear
            .aspectRatio(cardAspectRatio, contentMode: .fit)
            .overlay {
                if index < shorts.count {
                    let short = shorts[index]
                    ShortsCardView(video: short, corners: corners(index), onTap: { onSelect(short) })
                        .accessibilityIdentifier("shorts.card.\(short.id)")
                }
            }
    }

    /// Rounds the corners of a cell that have no other cell next to them.
    private func corners(_ index: Int) -> RectangleCornerRadii {
        let isTop = index < columns
        let isBottom = index + columns >= shorts.count
        let isLeading = index % columns == 0
        let isTrailing = index % columns == columns - 1 || index == shorts.count - 1
        return RectangleCornerRadii(
            topLeading: isTop && isLeading ? cornerRadius : 0,
            bottomLeading: isBottom && isLeading ? cornerRadius : 0,
            bottomTrailing: isBottom && isTrailing ? cornerRadius : 0,
            topTrailing: isTop && isTrailing ? cornerRadius : 0
        )
    }
}
#endif
