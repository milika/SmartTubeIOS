import SwiftUI

// MARK: - ThumbnailFillView
//
// Fills its frame with a thumbnail, cropped to fit (scaledToFill + clipped). Falls back
// through `fallbackURLs` on load error.
//
// Uses GeometryReader to give the image explicit dimensions so that scaledToFill is always
// constrained to exactly the offered frame — the only reliable way to prevent SwiftUI
// layout bleed with fill-mode images.

struct ThumbnailFillView: View {
    /// Primary URL to try first.
    let primaryURL: URL?
    /// Ordered fallbacks tried after `primaryURL` fails.
    var fallbackURLs: [URL] = []

    var body: some View {
        GeometryReader { geo in
            CachedThumbnail(urls: [primaryURL].compactMap { $0 } + fallbackURLs)
                .frame(width: geo.size.width, height: geo.size.height)
                .clipped()
        }
    }
}
