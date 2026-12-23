import SmartTubeIOSCore
import SwiftUI

// MARK: - SettingsView
//
// App preferences: the account row, then one row per page (see SettingsPages.swift).
// Must be placed inside a NavigationStack.

public struct SettingsView: View {
    @Environment(AuthService.self) private var auth
    @Environment(SettingsStore.self) private var store
    @State private var showSignIn = false
    /// #126: whether this visit to Settings has passed the PIN check. Not reset in
    /// `.onDisappear`, which also fires when a page is pushed. Instead the owner of the
    /// NavigationStack gives it a new identity when the user leaves Settings, which
    /// discards this state and any open page.
    @State private var isUnlocked = false

    public init() {}

    public var body: some View {
        Group {
            if let pinHash = store.settings.settingsPINHash, !isUnlocked {
                SettingsPINLockView(expectedHash: pinHash) { isUnlocked = true }
            } else {
                settingsList
                    // Setting a first PIN must not lock the visit it was set in.
                    .onAppear { isUnlocked = true }
            }
        }
    }

    private var settingsList: some View {
        Form {
            Section("Account") { accountRow }
            Section {
                pageLink(.player)
                pageLink(.interface)
                pageLink(.general)
            } header: {
                Text("App")
            }
            Section {
                pageLink(.sponsorBlock)
                pageLink(.deArrow)
            } header: {
                Text("Community")
            }
            Section {
                pageLink(.parentalControls)
                #if os(macOS)
                pageLink(.experimental)
                #endif
                pageLink(.about)
            } header: {
                Text("Privacy and Support")
            }
        }
        #if os(macOS)
        .formStyle(.grouped)
        #endif
        // A visible nav bar on tvOS conflicts with the TabView tab bar scroll-hide
        // animation (issue #102 / gh-34).
        #if os(tvOS)
        .toolbar(.hidden, for: .navigationBar)
        #else
        .navigationTitle("Settings")
        #endif
    }

    // MARK: - Rows

    @ViewBuilder
    private var accountRow: some View {
        if auth.isSignedIn {
            NavigationLink {
                ChannelSwitcherView()
            } label: {
                accountLabel {
                    Text(auth.accountName ?? "Unknown")
                        .font(.title3.weight(.semibold))
                    Text("Switch channel or sign out")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .accessibilityIdentifier("settings.channelLink")
        } else {
            Button {
                showSignIn = true
            } label: {
                accountLabel {
                    Text("Sign in with Google")
                        .font(.title3.weight(.semibold))
                }
            }
            .accessibilityIdentifier("settings.signInButton")
            .sheet(isPresented: $showSignIn) { SignInView() }
        }
    }

    private func accountLabel(@ViewBuilder text: () -> some View) -> some View {
        HStack(spacing: 14) {
            #if os(tvOS)
            ChannelAvatarView(url: auth.accountAvatarURL, size: 80)
            #else
            ChannelAvatarView(url: auth.accountAvatarURL, size: 54)
            #endif
            VStack(alignment: .leading, spacing: 2) { text() }
        }
        .padding(.vertical, 4)
    }

    private func pageLink(_ page: SettingsPage) -> some View {
        NavigationLink {
            page.destination
        } label: {
            Label {
                Text(page.title)
            } icon: {
                SettingsIconTile(page: page, size: Self.iconSize)
            }
        }
        .accessibilityIdentifier("settings.page.\(page.rawValue)")
    }

    #if os(tvOS)
    private static let iconSize: CGFloat = 48
    #else
    private static let iconSize: CGFloat = 29
    #endif
}

// MARK: - SettingsIconTile

/// Symbol or logo on a glossy rounded square, like an iOS 26 app icon: both the tile and
/// the artwork on it have a specular edge and a shadow. Drawn, so it looks the same on
/// every supported OS version.
struct SettingsIconTile: View {
    let page: SettingsPage
    let size: CGFloat

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
    }

    var body: some View {
        switch page.icon {
        case .symbol(let name, let color):
            tile(color.gradient) {
                artwork(scale: 0.54, highlight: 0.75) {
                    Image(systemName: name)
                        .resizable()
                        .foregroundStyle(.white.opacity(0.88))
                }
            }
        case .logo(let logo):
            tile(LinearGradient(colors: [.white, Color(white: 0.86)], startPoint: .top, endPoint: .bottom)) {
                // A stronger highlight would hide the thin lines of a logo.
                artwork(scale: 0.66, highlight: 0.35) { BrandLogoView(logo: logo) }
            }
        }
    }

    private func tile(_ background: some ShapeStyle, @ViewBuilder artwork: () -> some View) -> some View {
        artwork()
            .frame(width: size, height: size)
            .background {
                shape.fill(background)
                // Light falling on the top half.
                shape.fill(LinearGradient(colors: [.white.opacity(0.35), .clear], startPoint: .top, endPoint: .center))
            }
            .raised(in: shape, size: size, highlight: .glossy)
    }

    /// Fits `content` in a square whose side is `scale` of the tile's, so every icon has
    /// the same padding whatever its proportions. `highlight` is the opacity of its edge.
    private func artwork(scale: CGFloat, highlight: Double, @ViewBuilder content: () -> some View) -> some View {
        let edge = size * 0.016
        let fitted = content()
            .scaledToFit()
            .frame(width: size * scale, height: size * scale)
        return
            fitted
            .shadow(color: .black.opacity(0.3), radius: size * 0.03, y: size * 0.03)
            .overlay {
                // The part of the artwork that a copy moved down and right does not cover.
                Color.white.opacity(highlight)
                    .mask {
                        fitted
                            .overlay { fitted.offset(x: edge, y: edge).blendMode(.destinationOut) }
                            .compositingGroup()
                    }
            }
    }
}

// MARK: - SectionsSettingsView

/// Lets the user configure which sections appear in the sidebar / tab bar.
/// Mirrors Android's `MainUIData` section ordering/enabling UI.
struct SectionsSettingsView: View {
    @Environment(SettingsStore.self) private var store

    private let allSections = BrowseSection.allSections

    /// #156: visible sections in the user's own order (drag-to-reorder below), each
    /// resolved back to its `BrowseSection` for a title/icon.
    private var visibleSections: [BrowseSection] {
        store.settings.enabledSections.compactMap { type in allSections.first { $0.type == type } }
    }

    private var hiddenSections: [BrowseSection] {
        allSections.filter { !store.settings.enabledSections.contains($0.type) }
    }

    var body: some View {
        @Bindable var store = store
        List {
            Section {
                ForEach(visibleSections) { section in
                    HStack {
                        Text(section.title)
                        Spacer()
                        Button {
                            // Don't allow disabling the last section.
                            guard store.settings.enabledSections.count > 1 else { return }
                            store.settings.enabledSections.removeAll { $0 == section.type }
                        } label: {
                            Image(systemName: "minus.circle.fill")
                                .foregroundStyle(.red)
                        }
                        .buttonStyle(.plain)
                        .disabled(store.settings.enabledSections.count <= 1)
                    }
                }
                .onMove { offsets, destination in
                    store.settings.enabledSections.move(fromOffsets: offsets, toOffset: destination)
                }
            } header: {
                Text("Visible")
            } footer: {
                Text("Drag to reorder.")
            }

            if !hiddenSections.isEmpty {
                Section("Hidden") {
                    ForEach(hiddenSections) { section in
                        Button {
                            // Append to the end of the user's current order, rather than
                            // recomputing from canonical order, so re-enabling a section
                            // doesn't discard any reordering already done above.
                            store.settings.enabledSections.append(section.type)
                        } label: {
                            HStack {
                                Text(section.title).foregroundStyle(.primary)
                                Spacer()
                                Image(systemName: "plus.circle.fill").foregroundStyle(.green)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .navigationTitle("Visible Sections")
        #if os(iOS)
        .toolbar(.visible, for: .navigationBar)
        #endif
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }
}

// MARK: - SponsorBlockExcludedChannelsView

/// Lists channels excluded from SponsorBlock processing.
/// Channels can be added from ChannelView and removed here via swipe-to-delete.
struct SponsorBlockExcludedChannelsView: View {
    @Environment(SettingsStore.self) private var store

    var body: some View {
        @Bindable var store = store
        let sortedChannels = store.settings.sponsorBlockExcludedChannels
            .sorted { $0.value.localizedCompare($1.value) == .orderedAscending }
        return List {
            if sortedChannels.isEmpty {
                ContentUnavailableView(
                    "No Excluded Channels",
                    systemImage: "person.crop.circle.badge.minus",
                    description: Text(
                        "Open a channel and tap \u{201C}Exclude from SponsorBlock\u{201D} to add it here.")
                )
            } else {
                ForEach(sortedChannels, id: \.key) { channelId, title in
                    Text(title)
                }
                .onDelete { indices in
                    let ids = indices.map { sortedChannels[$0].key }
                    ids.forEach { store.settings.sponsorBlockExcludedChannels.removeValue(forKey: $0) }
                }
            }
        }
        .navigationTitle("Excluded Channels")
        #if os(iOS)
        .toolbar(.visible, for: .navigationBar)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            EditButton()
        }
        #endif
    }
}
