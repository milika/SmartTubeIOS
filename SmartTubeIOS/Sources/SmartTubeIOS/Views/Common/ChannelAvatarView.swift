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
        .overlay {
            Circle().strokeBorder(
                LinearGradient(
                    colors: [.white.opacity(0.55), .white.opacity(0), .white.opacity(0.15)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: max(1, size / 50)
            )
        }
        .shadow(color: .black.opacity(0.12), radius: 1, y: 1)
        .shadow(color: .black.opacity(0.25), radius: size * 0.08, y: size * 0.05)
        .accessibilityHidden(true)
    }
}
