import SmartTubeIOSCore
import SwiftUI

// MARK: - CacheSettingsSection

struct CacheSettingsSection: View {
    @Environment(SettingsStore.self) private var store
    @State private var bytesUsed = 0

    var body: some View {
        @Bindable var store = store
        Section {
            Picker("Thumbnail Limit", selection: $store.settings.thumbnailCacheLimit) {
                ForEach(AppSettings.thumbnailCacheLimits, id: \.self) { limit in
                    if limit == 0 {
                        Text("Off").tag(limit)
                    } else {
                        Text(verbatim: "\(limit) MB").tag(limit)  // verbatim: number and unit, same in every language
                    }
                }
            }
            .accessibilityIdentifier("settings.thumbnailCacheLimitPicker")
            LabeledContent("Storage Used", value: bytesUsed.formatted(.byteCount(style: .memory)))
            Button("Clear Cache", role: .destructive) {
                ImageStore.thumbnails.clear()
                ImageStore.avatars.clear()
                updateBytesUsed()
            }
            .disabled(bytesUsed == 0)
            .accessibilityIdentifier("settings.clearCacheButton")
        } header: {
            Text("Cache")
        } footer: {
            Text("Saved thumbnails and channel pictures load faster. When the limit is reached, the least used are replaced.")
        }
        .onAppear { updateBytesUsed() }
        .onChange(of: store.settings.thumbnailCacheLimit) { updateBytesUsed() }
    }

    private func updateBytesUsed() {
        bytesUsed = ImageStore.thumbnails.bytesOnDisk + ImageStore.avatars.bytesOnDisk
    }
}
