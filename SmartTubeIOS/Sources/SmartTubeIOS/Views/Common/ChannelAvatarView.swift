import SmartTubeIOSCore
import SwiftUI

// MARK: - ChannelAvatarView

/// Round channel picture set in a glass ring, with an edge highlight and a drop shadow.
struct ChannelAvatarView: View {
    let url: URL?
    /// Diameter of the picture, without the ring.
    let size: CGFloat

    @Environment(SettingsStore.self) private var store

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
                    colors: [.white.opacity(0.7), .white.opacity(0.05), .white.opacity(0.3)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: max(1, size / 50)
            )
        }
        .padding(size * 0.06)
        .modifier(GlassCircle(isGlassDisabled: store.settings.disableLiquidGlass))
        .shadow(color: .black.opacity(0.12), radius: 1, y: 1)
        .shadow(color: .black.opacity(0.28), radius: size * 0.1, y: size * 0.06)
        .accessibilityHidden(true)
    }
}

/// Liquid Glass where the system has it and the user hasn't turned it off, else a material.
private struct GlassCircle: ViewModifier {
    let isGlassDisabled: Bool

    func body(content: Content) -> some View {
        // Liquid Glass needs the iOS 26 SDK (Xcode 26, Swift 6.2).
        #if compiler(>=6.2)
        if #available(iOS 26.0, macOS 26.0, tvOS 26.0, *), !isGlassDisabled {
            content.glassEffect(.regular, in: .circle)
        } else {
            content.background(.ultraThinMaterial, in: Circle())
        }
        #else
        content.background(.ultraThinMaterial, in: Circle())
        #endif
    }
}
