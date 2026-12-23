import SmartTubeIOSCore
import SwiftUI

// MARK: - ChannelSwitcherView
//
// Account page of Settings: lists the signed-in account's channels (primary + Brand
// Accounts), switches the active one, and signs out. Feed view models reload on `.activeChannelDidChange`.

struct ChannelSwitcherView: View {
    @Environment(AuthService.self) private var auth
    @Environment(\.dismiss) private var dismiss
    @State private var showSignIn = false
    @State private var isLoading = true

    var body: some View {
        Group {
            if !auth.isSignedIn {
                ContentUnavailableView {
                    Label("Not Signed In", systemImage: AppSymbol.channel)
                } description: {
                    Text("Sign in to switch between your channels.")
                } actions: {
                    Button("Sign in with Google") { showSignIn = true }
                }
            } else {
                List {
                    accountHeader
                    channelsSection
                    Section {
                        Button("Sign Out", role: .destructive) {
                            auth.signOut()
                            dismiss()
                        }
                        .accessibilityIdentifier("settings.signOutButton")
                    }
                }
            }
        }
        .navigationTitle("Channel")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .sheet(isPresented: $showSignIn) { SignInView() }
        .task(id: auth.isSignedIn) {
            isLoading = true
            await auth.loadChannelsIfNeeded()
            isLoading = false
        }
    }

    private var accountHeader: some View {
        Section {
            VStack(spacing: 12) {
                ChannelAvatarView(url: auth.accountAvatarURL, size: 104)
                Text(auth.accountName ?? "Unknown")
                    .font(.title2.weight(.bold))
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .listRowBackground(Color.clear)
        }
    }

    private var channelsSection: some View {
        Section {
            if !auth.channels.isEmpty {
                ForEach(auth.channels.filter(\.isPrimary) + auth.channels.filter { !$0.isPrimary }) { channel in
                    channelRow(channel)
                }
            } else if isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity)
            } else {
                Text("Could not load the channels of this account.")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func channelRow(_ channel: YouTubeChannel) -> some View {
        Button {
            auth.selectChannel(channel)
        } label: {
            HStack(spacing: 12) {
                ChannelAvatarView(url: channel.avatarURL, size: 40)
                VStack(alignment: .leading, spacing: 2) {
                    Text(channel.name)
                        .foregroundStyle(.primary)
                    if channel.isPrimary {
                        Text("Primary account")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                if channel.pageId == auth.activePageId {
                    Image(systemName: AppSymbol.checkmark)
                        .foregroundStyle(Color.accentColor)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
