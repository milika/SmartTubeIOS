import SwiftUI

// MARK: - ChannelAvatarView

/// Round channel picture with an edge highlight and a drop shadow. A picture that was shown
/// before appears without loading.
struct ChannelAvatarView: View {
    let url: URL?
    let size: CGFloat
    @State private var loaded: (url: URL, image: CGImage)?

    private var image: CGImage? {
        guard let url else { return nil }
        if let loaded, loaded.url == url { return loaded.image }
        return AvatarImageStore.shared.image(for: url)
    }

    var body: some View {
        Group {
            if let image {
                Image(decorative: image, scale: 1)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()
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
        .task(id: url) {
            guard let url, let image = await AvatarImageStore.shared.load(url), !Task.isCancelled else { return }
            loaded = (url, image)
        }
    }
}
