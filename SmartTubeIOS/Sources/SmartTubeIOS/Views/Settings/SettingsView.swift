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

/// White symbol or logo on a colored rounded square, as in the system Settings app.
/// The square is Liquid Glass where available.
struct SettingsIconTile: View {
    let page: SettingsPage
    let size: CGFloat
    @Environment(SettingsStore.self) private var store

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
    }

    var body: some View {
        switch page.icon {
        case .symbol(let name, let color):
            tile(color) {
                glass(Image(systemName: name).resizable().scaledToFit())
                    .frame(width: size * 0.54, height: size * 0.54)
            }
        case .logo(let logo, let color):
            tile(color) {
                glass(logo.fill(style: FillStyle(eoFill: true)))
                    .frame(width: size * 0.6, height: size * 0.6)
            }
        }
    }

    /// Makes a symbol look like the glass layers of system icons: the tile's color shows
    /// through it and its edges catch light. Drawn, because `glassEffect` needs a `Shape`
    /// and symbols are not shapes.
    private func glass(_ symbol: some View) -> some View {
        let edge = max(0.5, size * 0.014)
        return
            symbol
            .foregroundStyle(
                LinearGradient(
                    colors: [.white.opacity(0.85), .white.opacity(0.6)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .overlay { edgeLight(on: symbol, offset: edge).opacity(0.9) }
            .overlay { edgeLight(on: symbol, offset: -edge).opacity(0.45) }
    }

    /// White where `symbol` is not covered by a copy of itself moved diagonally by `offset`:
    /// the top left edges, or the bottom right ones if `offset` is negative.
    private func edgeLight(on symbol: some View, offset: CGFloat) -> some View {
        symbol
            .foregroundStyle(.white)
            .overlay {
                symbol
                    .foregroundStyle(.white)
                    .offset(x: offset, y: offset)
                    .blendMode(.destinationOut)
            }
            .compositingGroup()
    }

    @ViewBuilder
    private func tile(_ color: Color, @ViewBuilder artwork: () -> some View) -> some View {
        let content = artwork()
            .shadow(color: .black.opacity(0.15), radius: size * 0.03, y: size * 0.02)
            .frame(width: size, height: size)
        // Liquid Glass needs the iOS 26 SDK (Xcode 26, Swift 6.2).
        #if compiler(>=6.2)
        if #available(iOS 26.0, macOS 26.0, tvOS 26.0, *), !store.settings.disableLiquidGlass {
            // The glass is the tile itself, so nothing shows around it. The color behind it
            // shows while the system redraws the glass, which is gray when the app reopens.
            content
                .glassEffect(.regular.tint(color), in: shape)
                .background(color, in: shape)
        } else {
            content.background(color.gradient, in: shape).raised(in: shape, size: size)
        }
        #else
        content.background(color.gradient, in: shape).raised(in: shape, size: size)
        #endif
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
