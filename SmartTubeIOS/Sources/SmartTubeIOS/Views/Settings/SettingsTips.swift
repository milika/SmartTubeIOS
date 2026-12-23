import SwiftUI

// MARK: - SettingsTip

/// One short explanation shown by "Learn More" on a settings page.
struct SettingsTip: Identifiable {
    let id: Int
    let title: LocalizedStringKey
    let text: LocalizedStringKey
}

extension SettingsPage {
    /// Shown under the title at the top of the page.
    var summary: LocalizedStringKey {
        switch self {
        case .player: "Choose how videos play and what happens when they end."
        case .interface: "Change how the app looks and which videos it shows."
        case .general: "Manage your watch history and sync between devices."
        case .sponsorBlock: "Skip sponsors, intros and other parts of a video."
        case .deArrow: "Replace clickbait titles and thumbnails."
        case .parentalControls: "Lock Settings with a PIN."
        case .experimental: "Try features that are still being tested."
        case .about: "See app information, control analytics and get help."
        }
    }

    var tips: [SettingsTip] {
        tipTexts.enumerated().map { SettingsTip(id: $0.offset, title: $0.element.0, text: $0.element.1) }
    }

    private var tipTexts: [(LocalizedStringKey, LocalizedStringKey)] {
        switch self {
        case .player:
            [
                (
                    "Playback Speed",
                    "Sets how fast videos play. 1× is normal speed. It applies to the next video you open."
                ),
                (
                    "When Video Ends",
                    "Nothing stops at the end. Loop plays the same video again. Autoplay starts a suggested video."
                ),
                ("Playing from your queue", "The queue moves on to its next video unless you choose Loop."),
                ("Background Playback", "Lets audio continue after you leave the app. Turn it off to pause instead."),
            ]
        case .interface:
            [
                ("Thumbnails", "High Resolution looks sharper but uses more data. Compact fits more videos on screen."),
                ("Hide Watched Videos", "Hides a video once you have watched more of it than the threshold you set."),
                (
                    "Per-Device Recommendations",
                    "Lets YouTube tailor the home feed to this device. Turn it off to get YouTube's default feed."
                ),
                ("Visible Sections", "Choose which sections appear and drag them into the order you want."),
            ]
        case .general:
            [
                ("Watch History", "When disabled, your place in videos isn't saved and the History section is empty."),
                ("Clear Watch History", "Only clears the history saved on this device, not the one on YouTube."),
                (
                    "Sync to iCloud",
                    "Syncs subscriptions, RSS feeds, watch progress and your queue between your devices."
                ),
            ]
        case .sponsorBlock:
            [
                (
                    "What it does",
                    "Viewers mark the parts of a video that are sponsors, intros and so on. SmartTube can skip them."
                ),
                (
                    "Skip, Show Toast or Nothing",
                    "Skip jumps ahead by itself. Show Toast asks first. Nothing plays the part."
                ),
                ("Min. Segment Length", "Parts shorter than this always play."),
                ("Excluded Channels", "Nothing is skipped on these channels. Add one from the channel's own page."),
            ]
        case .deArrow:
            [
                (
                    "What it does",
                    "Viewers suggest clearer titles and thumbnails. SmartTube shows them instead of the originals."
                ),
                (
                    "If nothing changes",
                    "Many videos have no suggestions yet, so they keep their original title and thumbnail."
                ),
            ]
        case .parentalControls:
            [
                ("What it locks", "The PIN protects Settings only. Videos and the rest of the app stay open."),
                ("When it asks", "You enter the PIN each time you open Settings."),
                ("Remember your PIN", "SmartTube can't show or recover a forgotten PIN."),
            ]
        case .experimental:
            [
                (
                    "IFrame Player",
                    "Plays videos in YouTube's own player. It shows ads and you can't choose the quality."
                ),
                ("When to use it", "Try it if a video won't play in the standard player."),
            ]
        case .about:
            [
                (
                    "Analytics & Crash Reporting",
                    "Helps the developers find problems. Restart the app after changing it."
                ),
                (
                    "Send Diagnostic Report",
                    "Sends recent app activity to the developers. Use it right after something goes wrong."
                ),
                ("Reset All Settings", "Returns every setting to its default, including the PIN."),
            ]
        }
    }
}

// MARK: - SettingsTipsView

struct SettingsTipsView: View {
    let page: SettingsPage
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(page.tips) { tip in
                VStack(alignment: .leading, spacing: 4) {
                    Text(tip.title)
                        .font(.headline)
                    Text(tip.text)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
                #if os(tvOS)
                .focusable()  // lets the remote scroll the list
                #endif
            }
            .navigationTitle(page.title)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .accessibilityIdentifier("settings.tips.doneButton")
                }
            }
        }
        #if os(iOS)
        .presentationDetents([.medium, .large])
        #elseif os(macOS)
        .frame(minWidth: 420, minHeight: 380)
        #endif
    }
}
