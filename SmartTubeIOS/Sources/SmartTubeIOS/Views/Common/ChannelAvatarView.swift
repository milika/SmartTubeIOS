import SwiftUI

// MARK: - ChannelAvatarView

/// Round channel picture with an edge highlight and a drop shadow.
struct ChannelAvatarView: View {
    let url: URL?
    let size: CGFloat

    var body: some View {
        AsyncImage(url: url) { phase in
            if case .success(let image) = phase {
                image.resizable().scaledToFill()
            } else {
                Circle().fill(Color.secondary.opacity(0.3))
                    .overlay {
                        Image(systemName: AppSymbol.person)
                            .font(.system(size: size * 0.45))
                            .foregroundStyle(.secondary)
                    }
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .raised(in: Circle(), size: size)
        .accessibilityHidden(true)
    }
}
