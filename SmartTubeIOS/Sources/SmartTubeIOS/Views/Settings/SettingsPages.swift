import SmartTubeIOSCore
import SwiftUI

// MARK: - Settings pages
//
// One page per row of `SettingsView`. Each page is its own view so that it observes
// `SettingsStore` directly and updates while the root list is covered.

enum SettingsPage: String {
    case player, interface, general, sponsorBlock, deArrow, parentalControls, experimental, about

    var title: LocalizedStringKey {
        switch self {
        case .player: "Player"
        case .interface: "Interface"
        case .general: "General"
        case .sponsorBlock: "SponsorBlock"
        case .deArrow: "DeArrow"
        case .parentalControls: "Parental Controls"
        case .experimental: "Experimental"
        case .about: "About"
        }
    }

    /// Shown under the title at the top of the page.
    var summary: LocalizedStringKey {
        switch self {
        case .player: "Choose how videos play, repeat and continue."
        case .interface: "Change how the app looks and which videos it shows."
        case .general: "Manage your watch history and sync between devices."
        case .sponsorBlock: "Skip sponsors, intros and other segments marked by the community."
        case .deArrow: "Replace clickbait titles and thumbnails with community-sourced alternatives."
        case .parentalControls: "Keep others from changing your settings."
        case .experimental: "Try features that are still being tested."
        case .about: "See app information, control analytics and get help."
        }
    }

    var symbol: String {
        switch self {
        case .player: AppSymbol.playerSettings
        case .interface: AppSymbol.interfaceSettings
        case .general: AppSymbol.settings
        case .sponsorBlock: AppSymbol.sponsorBlock
        case .deArrow: AppSymbol.deArrow
        case .parentalControls: AppSymbol.lock
        case .experimental: AppSymbol.experimental
        case .about: AppSymbol.info
        }
    }

    var color: Color {
        switch self {
        case .player: .red
        case .interface: .blue
        case .general: .gray
        case .sponsorBlock: .green
        case .deArrow: .indigo
        case .parentalControls: .orange
        case .experimental: .purple
        case .about: .gray
        }
    }

    @MainActor @ViewBuilder
    var destination: some View {
        switch self {
        case .player: PlayerSettingsPage()
        case .interface: InterfaceSettingsPage()
        case .general: GeneralSettingsPage()
        case .sponsorBlock: SponsorBlockSettingsPage()
        case .deArrow: DeArrowSettingsPage()
        case .parentalControls: ParentalControlsSettingsPage()
        case .experimental:
            #if os(macOS)
            ExperimentalSettingsPage()
            #else
            EmptyView()
            #endif
        case .about: AboutSettingsPage()
        }
    }
}

/// Shared layout of a settings page: icon, title and summary, then the page's sections.
private struct SettingsPageForm<Content: View>: View {
    let page: SettingsPage
    @ViewBuilder let content: Content

    var body: some View {
        Form {
            Section {
                VStack(spacing: 10) {
                    SettingsIconTile(page: page, size: 60)
                        .accessibilityHidden(true)
                    Text(page.title)
                        .font(.title2.weight(.bold))
                    Text(page.summary)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }
            content
        }
        #if os(macOS)
        .formStyle(.grouped)
        #endif
        .navigationTitle(page.title)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }
}

// MARK: - Player

struct PlayerSettingsPage: View {
    @Environment(SettingsStore.self) private var store

    var body: some View {
        @Bindable var store = store
        SettingsPageForm(page: .player) {
            Section {
                Picker("Playback Speed", selection: $store.settings.playbackSpeed) {
                    ForEach(AppSettings.availableSpeeds, id: \.self) { s in
                        Text(s == 1.0 ? "Normal" : "\(s, specifier: "%.2g")×").tag(s)
                    }
                }

                #if !os(iOS)
                Picker("Default Quality", selection: $store.settings.preferredQuality) {
                    ForEach(AppSettings.VideoQuality.allCases, id: \.self) { q in
                        Text(q.rawValue.capitalized).tag(q)
                    }
                }
                .accessibilityIdentifier("settings.preferredQualityPicker")

                Picker("Preferred Audio Language", selection: $store.settings.preferredAudioLanguage) {
                    Text("System Default").tag(nil as String?)
                    Divider()
                    Text("English").tag("en" as String?)
                    Text("Spanish").tag("es" as String?)
                    Text("French").tag("fr" as String?)
                    Text("German").tag("de" as String?)
                    Text("Japanese").tag("ja" as String?)
                    Text("Korean").tag("ko" as String?)
                    Text("Portuguese (Brazil)").tag("pt-BR" as String?)
                    Text("Chinese (Simplified)").tag("zh-Hans" as String?)
                    Divider()
                    Text("Original Track Only").tag("original" as String?)
                }
                .accessibilityIdentifier("settings.preferredAudioLanguageRow")
                #endif

                #if os(tvOS)
                Picker("Seek Back", selection: $store.settings.seekBackSeconds) {
                    ForEach(AppSettings.availableSeekOptions, id: \.self) { s in
                        Text("\(s) s").tag(s)
                    }
                }
                .accessibilityIdentifier("settings.seekBackRow")
                Picker("Seek Forward", selection: $store.settings.seekForwardSeconds) {
                    ForEach(AppSettings.availableSeekOptions, id: \.self) { s in
                        Text("\(s) s").tag(s)
                    }
                }
                .accessibilityIdentifier("settings.seekForwardRow")
                #elseif os(macOS)
                Stepper(
                    "Seek Back: \(store.settings.seekBackSeconds) s",
                    value: $store.settings.seekBackSeconds,
                    in: 5...60,
                    step: 5
                )
                .accessibilityIdentifier("settings.seekBackRow")
                Stepper(
                    "Seek Forward: \(store.settings.seekForwardSeconds) s",
                    value: $store.settings.seekForwardSeconds,
                    in: 5...60,
                    step: 5
                )
                .accessibilityIdentifier("settings.seekForwardRow")
                #endif

                #if !os(iOS)
                Picker("Hide Controls After", selection: $store.settings.controlsHideTimeout) {
                    Text("2s").tag(2)
                    Text("3s").tag(3)
                    Text("4s").tag(4)
                    Text("5s").tag(5)
                    Text("8s").tag(8)
                    Text("10s").tag(10)
                }

                Picker("Video Fit", selection: $store.settings.videoGravityMode) {
                    Text("Fit (letterbox)").tag(AppSettings.VideoGravityMode.fit)
                    Text("Fill (crop)").tag(AppSettings.VideoGravityMode.fill)
                }

                Toggle("Prefer H.264 Codec", isOn: $store.settings.preferH264)
                    .accessibilityIdentifier("settings.preferH264Toggle")
                #endif
            } header: {
                Text("Playback")
            } footer: {
                Text("These are the defaults for every video you open.")
            }
            Section {
                Toggle("Loop Video", isOn: $store.settings.loopEnabled)
                Toggle("Shuffle", isOn: $store.settings.shuffleEnabled)

                Toggle("Autoplay next video", isOn: $store.settings.autoplayEnabled)
                Toggle("Background Playback", isOn: $store.settings.backgroundPlaybackEnabled)
            } header: {
                Text("Repeat and Autoplay")
            } footer: {
                Text("Choose what happens when a video ends or you leave the app.")
            }
        }
    }
}

// MARK: - General

struct GeneralSettingsPage: View {
    @Environment(SettingsStore.self) private var store

    var body: some View {
        @Bindable var store = store
        SettingsPageForm(page: .general) {
            Section {
                Picker("Watch History", selection: $store.settings.historyState) {
                    Text("Enabled").tag(AppSettings.HistoryState.enabled)
                    Text("Disabled").tag(AppSettings.HistoryState.disabled)
                }
                if !LocalWatchHistoryStore.shared.entries.isEmpty {
                    Button("Clear Watch History on This Device", role: .destructive) {
                        LocalWatchHistoryStore.shared.clear()
                    }
                    .accessibilityIdentifier("settings.clearLocalHistoryButton")
                }
            } header: {
                Text("History")
            } footer: {
                Text(
                    "Watch history is saved on this device. SmartTube also tries to report watches to your YouTube account, but YouTube may not always record them."
                )
            }
            Section {
                Toggle("Sync to iCloud", isOn: $store.settings.iCloudSyncEnabled)
                    .accessibilityIdentifier("settings.iCloudSyncToggle")
            } header: {
                Text("iCloud")
            } footer: {
                Text("Syncs subscriptions, RSS feeds, watch progress and your queue between your devices.")
            }
        }
    }
}

// MARK: - Interface

struct InterfaceSettingsPage: View {
    @Environment(SettingsStore.self) private var store

    private enum ThumbnailStyle: Hashable {
        case standard, highResolution, compact
    }

    /// UI-only view over the two independent `compactThumbnails` / `highResThumbnails` flags.
    private var thumbnailStyle: Binding<ThumbnailStyle> {
        Binding(
            get: {
                if store.settings.compactThumbnails { return .compact }
                return store.settings.highResThumbnails ? .highResolution : .standard
            },
            set: { style in
                store.settings.compactThumbnails = style == .compact
                store.settings.highResThumbnails = style == .highResolution
            }
        )
    }

    var body: some View {
        @Bindable var store = store
        SettingsPageForm(page: .interface) {
            Section {
                Picker("Theme", selection: $store.settings.themeName) {
                    ForEach(AppSettings.ThemeName.allCases, id: \.self) { t in
                        Text(t.rawValue).tag(t)
                    }
                }
                .accessibilityIdentifier("settings.themeRow")
                Picker("Accent Color", selection: $store.settings.accentColor) {
                    ForEach(AppSettings.AccentColorChoice.allCases, id: \.self) { choice in
                        Label {
                            Text(choice.displayName)
                        } icon: {
                            choice.swatch
                        }
                        .tag(choice)
                    }
                }
                .accessibilityIdentifier("settings.accentColorPicker")
                Picker("Thumbnails", selection: thumbnailStyle) {
                    Text("Standard").tag(ThumbnailStyle.standard)
                    Text("High Resolution").tag(ThumbnailStyle.highResolution)
                    Text("Compact").tag(ThumbnailStyle.compact)
                }
                .accessibilityIdentifier("settings.thumbnailStylePicker")
                #if !os(tvOS)
                Picker("Columns (Portrait)", selection: $store.settings.gridColumnsPortrait) {
                    ForEach(AppSettings.availableGridColumnCounts, id: \.self) { Text("\($0)").tag($0) }
                }
                .disabled(store.settings.compactThumbnails)
                .accessibilityIdentifier("settings.gridColumnsPortraitPicker")
                Picker("Columns (Landscape)", selection: $store.settings.gridColumnsLandscape) {
                    ForEach(AppSettings.availableGridColumnCounts, id: \.self) { Text("\($0)").tag($0) }
                }
                .disabled(store.settings.compactThumbnails)
                .accessibilityIdentifier("settings.gridColumnsLandscapePicker")
                #endif
                #if os(iOS)
                if #available(iOS 26.0, *) {
                    Toggle("Disable Liquid Glass", isOn: $store.settings.disableLiquidGlass)
                        .accessibilityIdentifier("settings.disableLiquidGlassToggle")
                }
                #endif
            } header: {
                Text("Appearance")
            } footer: {
                Text("Change the colors, thumbnails and layout of video lists.")
            }
            Section {
                Toggle("Hide Shorts", isOn: $store.settings.hideShorts)
                    .accessibilityIdentifier("settings.hideShortsToggle")
                Toggle("Hide Live Shorts", isOn: $store.settings.hideLiveShorts)
                    .accessibilityIdentifier("settings.hideLiveShortsToggle")
                Toggle("Hide Video Premieres", isOn: $store.settings.hideVideoPremieres)
                    .accessibilityIdentifier("settings.hideVideoPremieresToggle")
                Toggle("Per-Device Recommendations", isOn: $store.settings.perDeviceRecommendationsEnabled)
                    .accessibilityIdentifier("settings.perDeviceRecommendationsToggle")
                Toggle("Hide Watched Videos", isOn: $store.settings.hideWatchedVideos)
                    .accessibilityIdentifier("settings.hideWatchedVideosToggle")
                Toggle("Hide Most Relevant section", isOn: $store.settings.hideMostRelevantSection)
                    .accessibilityIdentifier("settings.hideMostRelevantSectionToggle")
                if store.settings.hideWatchedVideos {
                    #if os(tvOS)
                    // tvOS has no Stepper.
                    Picker("Watched threshold", selection: $store.settings.hideWatchedThreshold) {
                        ForEach(Array(stride(from: 50, through: 100, by: 5)), id: \.self) { percent in
                            Text("\(percent)%").tag(Double(percent) / 100)
                        }
                    }
                    .accessibilityIdentifier("settings.hideWatchedThresholdStepper")
                    #else
                    Stepper(
                        "Watched threshold: \(Int(store.settings.hideWatchedThreshold * 100))%",
                        value: $store.settings.hideWatchedThreshold, in: 0.5...1.0, step: 0.05
                    )
                    .accessibilityIdentifier("settings.hideWatchedThresholdStepper")
                    #endif
                }
            } header: {
                Text("Videos")
            } footer: {
                Text("Choose which videos appear in your feeds.")
            }
            Section {
                NavigationLink("Visible Sections") {
                    SectionsSettingsView()
                        .environment(store)
                }
                .accessibilityIdentifier("settings.visibleSectionsLink")
            } header: {
                Text("Home")
            } footer: {
                Text("Choose which sections appear on Home and in what order.")
            }
        }
    }
}

// MARK: - SponsorBlock

struct SponsorBlockSettingsPage: View {
    @Environment(SettingsStore.self) private var store

    var body: some View {
        @Bindable var store = store
        SettingsPageForm(page: .sponsorBlock) {
            Section {
                Toggle("Enable SponsorBlock", isOn: $store.settings.sponsorBlockEnabled)
                    .accessibilityIdentifier("settings.sponsorBlockToggle")
            } header: {
                Text("Segments")
            } footer: {
                Text("Turn this on to choose what happens to each kind of segment.")
            }

            if store.settings.sponsorBlockEnabled {
                Section {
                    ForEach(SponsorSegment.Category.allCases, id: \.self) { cat in
                        HStack {
                            Circle()
                                .fill(cat.color)
                                .frame(width: 10, height: 10)
                            Picker(
                                cat.displayName,
                                selection: Binding(
                                    get: { store.settings.sponsorBlockActions[cat] ?? .nothing },
                                    set: { store.settings.sponsorBlockActions[cat] = $0 }
                                )
                            ) {
                                Text("Skip").tag(AppSettings.SponsorBlockAction.skip)
                                Text("Show Toast").tag(AppSettings.SponsorBlockAction.showToast)
                                Text("Nothing").tag(AppSettings.SponsorBlockAction.nothing)
                            }
                            .accessibilityIdentifier("settings.sponsorBlock.\(cat.rawValue)")
                        }
                    }
                } header: {
                    Text("Categories")
                } footer: {
                    Text("Skip: skips automatically. Show Toast: shows a skip button. Nothing: plays through.")
                }
                Section {
                    // Minimum segment duration
                    Picker("Min. Segment Length", selection: $store.settings.sponsorBlockMinSegmentDuration) {
                        Text("Off").tag(0.0)
                        Text("1s").tag(1.0)
                        Text("2s").tag(2.0)
                        Text("5s").tag(5.0)
                        Text("10s").tag(10.0)
                    }

                    // Excluded channels
                    NavigationLink("Excluded Channels (\(store.settings.sponsorBlockExcludedChannels.count))") {
                        SponsorBlockExcludedChannelsView()
                    }
                    .accessibilityIdentifier("settings.sponsorBlockExcludedChannels")
                } header: {
                    Text("Exceptions")
                } footer: {
                    Text("Shorter segments and excluded channels always play in full.")
                }
            }
        }
    }
}

// MARK: - DeArrow

struct DeArrowSettingsPage: View {
    @Environment(SettingsStore.self) private var store

    var body: some View {
        @Bindable var store = store
        SettingsPageForm(page: .deArrow) {
            Section {
                Toggle("Enable DeArrow", isOn: $store.settings.deArrowEnabled)
            } header: {
                Text("Titles and Thumbnails")
            } footer: {
                Text("Suggestions come from the DeArrow community.")
            }
        }
    }
}

// MARK: - Parental Controls

struct ParentalControlsSettingsPage: View {
    @Environment(SettingsStore.self) private var store
    @State private var parentalControlsSheetMode: ParentalControlsMode?

    var body: some View {
        SettingsPageForm(page: .parentalControls) {
            Section {
                if store.settings.settingsPINHash == nil {
                    Button("Set PIN") { parentalControlsSheetMode = .set }
                        .accessibilityIdentifier("settings.setPINButton")
                } else {
                    Button("Change PIN") { parentalControlsSheetMode = .change }
                        .accessibilityIdentifier("settings.changePINButton")
                    Button("Remove PIN", role: .destructive) { parentalControlsSheetMode = .remove }
                        .accessibilityIdentifier("settings.removePINButton")
                }
            } header: {
                Text("Settings PIN")
            } footer: {
                Text("When a PIN is set, it must be entered every time this Settings screen is opened.")
            }
        }
        .sheet(item: $parentalControlsSheetMode) { mode in
            ParentalControlsSheet(mode: mode)
        }
    }
}

// MARK: - Experimental (macOS)

#if os(macOS)
struct ExperimentalSettingsPage: View {
    @Environment(SettingsStore.self) private var store

    var body: some View {
        @Bindable var store = store
        SettingsPageForm(page: .experimental) {
            Section {
                Toggle("IFrame Player (TOS-compliant, shows ads)", isOn: $store.settings.useTOSPlayerOnMac)
                    .accessibilityIdentifier("settings.useTOSPlayerOnMacToggle")
            } header: {
                Text("Player")
            } footer: {
                Text(
                    "Uses YouTube's official embedded player instead of the direct stream pipeline. Quality selection is unavailable. Ads will play. Useful for videos that refuse to play via the standard path."
                )
            }
        }
    }
}
#endif

// MARK: - About

struct AboutSettingsPage: View {
    @Environment(SettingsStore.self) private var store
    @State private var reportSent = false
    #if os(tvOS)
    @State private var showGithubQR = false
    #endif

    var body: some View {
        @Bindable var store = store
        SettingsPageForm(page: .about) {
            Section {
                LabeledContent("Version", value: appVersion)
                #if os(tvOS)
                Button {
                    showGithubQR = true
                } label: {
                    Label("View on GitHub", systemImage: "chevron.left.forwardslash.chevron.right")
                }
                #else
                Link(destination: URL(string: "https://github.com/milika/SmartTubeIOS")!) {
                    Label("View on GitHub", systemImage: "chevron.left.forwardslash.chevron.right")
                }
                #endif
            } header: {
                Text("App")
            } footer: {
                Text("SmartTube is open source.")
            }
            Section {
                Toggle("Disable Analytics & Crash Reporting", isOn: $store.settings.disableAnalytics)
                    .accessibilityIdentifier("settings.disableAnalyticsToggle")
            } header: {
                Text("Privacy")
            } footer: {
                Text("Restart the app for this to take effect.")
            }
            Section {
                Button {
                    CrashlyticsLogger.sendDiagnosticReport()
                    reportSent = true
                } label: {
                    if reportSent {
                        Label("Report Sent", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    } else {
                        Label("Send Diagnostic Report", systemImage: "ladybug")
                    }
                }
                .disabled(reportSent || store.settings.disableAnalytics)
                .accessibilityIdentifier("settings.sendDiagnosticReportButton")
            } header: {
                Text("Support")
            } footer: {
                Text("Sends recent app activity to the developers to help find a problem.")
            }
            Section {
                Button("Reset All Settings", role: .destructive) { store.reset() }
                    .accessibilityIdentifier("settings.resetAllButton")
            } header: {
                Text("Reset")
            } footer: {
                Text("Returns every setting to its default.")
            }
        }
        #if os(tvOS)
        .sheet(isPresented: $showGithubQR) {
            GitHubQRView()
        }
        #endif
    }

    private var appVersion: String {
        let v = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        let b = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        return "\(v) (\(b))"
    }
}

// MARK: - GitHubQRView (tvOS)

#if os(tvOS)
private struct GitHubQRView: View {
    @Environment(\.dismiss) private var dismiss

    private let githubURL = "https://github.com/milika/SmartTubeIOS"

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.opacity(0.85).ignoresSafeArea()

            VStack(spacing: 32) {
                VStack(spacing: 12) {
                    Image(systemName: "chevron.left.forwardslash.chevron.right")
                        .font(.system(size: 56))
                        .foregroundStyle(.white)

                    Text("SmartTube on GitHub")
                        .font(.largeTitle).fontWeight(.bold)

                    Text("Scan the QR code with your phone to view the project on GitHub.")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }

                QRCodeView(content: githubURL)
                    .frame(width: 280, height: 280)
                    .padding(16)
                    .background(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 20))

                Text(githubURL)
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }
            .padding(60)
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            Button {
                dismiss()
            } label: {
                Label("Close", systemImage: "xmark")
                    .font(.headline)
            }
            .padding(40)
        }
    }
}
#endif
