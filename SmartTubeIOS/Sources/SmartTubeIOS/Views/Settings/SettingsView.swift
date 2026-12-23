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
            Section { accountRow }
            Section {
                pageLink("Player", icon: AppSymbol.playerSettings, color: .red, id: "player") { PlayerSettingsPage() }
                pageLink("Interface", icon: AppSymbol.interfaceSettings, color: .blue, id: "interface") {
                    InterfaceSettingsPage()
                }
                pageLink("General", icon: AppSymbol.settings, color: .gray, id: "general") { GeneralSettingsPage() }
            }
            Section {
                pageLink("SponsorBlock", icon: AppSymbol.sponsorBlock, color: .green, id: "sponsorBlock") {
                    SponsorBlockSettingsPage()
                }
                pageLink("DeArrow", icon: AppSymbol.deArrow, color: .indigo, id: "deArrow") { DeArrowSettingsPage() }
            }
            Section {
                pageLink("Parental Controls", icon: AppSymbol.lock, color: .orange, id: "parentalControls") {
                    ParentalControlsSettingsPage()
                }
                #if os(macOS)
                pageLink("Experimental", icon: AppSymbol.experimental, color: .purple, id: "experimental") {
                    ExperimentalSettingsPage()
                }
                #endif
                pageLink("About", icon: AppSymbol.info, color: .gray, id: "about") { AboutSettingsPage() }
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
                    Text("Channel")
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
        HStack(spacing: 16) {
            #if os(tvOS)
            ChannelAvatarView(url: auth.accountAvatarURL, size: 96)
            #else
            ChannelAvatarView(url: auth.accountAvatarURL, size: 68)
            #endif
            VStack(alignment: .leading, spacing: 2) { text() }
        }
        .padding(.vertical, 6)
    }

    private func pageLink(
        _ title: LocalizedStringKey, icon: String, color: Color, id: String,
        @ViewBuilder page: () -> some View
    ) -> some View {
        NavigationLink {
            page()
        } label: {
            Label {
                Text(title)
            } icon: {
                SettingsIconTile(symbol: icon, color: color)
            }
        }
        .accessibilityIdentifier("settings.page.\(id)")
    }
}

// MARK: - SettingsIconTile

/// White symbol on a colored rounded square, as in the system Settings app.
private struct SettingsIconTile: View {
    let symbol: String
    let color: Color

    #if os(tvOS)
    private let size: CGFloat = 48
    #else
    private let size: CGFloat = 29
    #endif

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.52, weight: .medium))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(color.gradient, in: RoundedRectangle(cornerRadius: size * 0.24, style: .continuous))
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
                Text("Visible — drag to reorder")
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
