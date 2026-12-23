import SmartTubeIOSCore
import SwiftUI

// MARK: - ChannelSwitcherView
//
// Account page of Settings: lists the signed-in account's channels (primary + Brand
// Accounts), switches channel or Google account, adds accounts and signs out. Feed view
// models reload on `.activeChannelDidChange`.

struct ChannelSwitcherView: View {
    @Environment(AuthService.self) private var auth
    @Environment(\.dismiss) private var dismiss
    @State private var showSignIn = false
    @State private var switchingAccountID: UUID?
    @State private var switchError: String?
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
                    accountsSection
                    Section {
                        Button("Sign Out", role: .destructive) {
                            auth.signOut()
                            dismiss()
                        }
                        .accessibilityIdentifier("settings.signOutButton")
                    } footer: {
                        Text("Signs out this Google account and all of its channels.")
                    }
                }
            }
        }
        .navigationTitle("Channel")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .sheet(isPresented: $showSignIn) { SignInView() }
        .alert(
            "Could Not Switch Account",
            isPresented: Binding(get: { switchError != nil }, set: { if !$0 { switchError = nil } })
        ) {
            Button("OK") {}
        } message: {
            Text(switchError ?? "")
        }
        .task(id: auth.isSignedIn) {
            isLoading = true
            await auth.loadChannelsIfNeeded()
            isLoading = false
        }
    }

    private var accountHeader: some View {
        Section {
            VStack(spacing: 12) {
                ChannelAvatarView(url: auth.accountAvatarURL, size: 88)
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
        } header: {
            Text("Channels")
        } footer: {
            Text("Choose which channel you use for your feeds, history and subscriptions.")
        }
    }

    private var accountsSection: some View {
        Section {
            ForEach(auth.otherAccounts) { account in
                accountRow(account)
            }
            Button {
                showSignIn = true
            } label: {
                Label("Add Account", systemImage: AppSymbol.addAccount)
            }
            .accessibilityIdentifier("settings.addAccountButton")
        } header: {
            Text("Accounts")
        } footer: {
            Text("Add another Google account to switch between accounts without signing in again.")
        }
        .disabled(switchingAccountID != nil)
    }

    private func accountRow(_ account: SavedAccount) -> some View {
        Button {
            switchingAccountID = account.id
            Task {
                do { try await auth.switchAccount(to: account) } catch {
                    switchError = error.localizedDescription
                }
                switchingAccountID = nil
            }
        } label: {
            HStack(spacing: 12) {
                ChannelAvatarView(url: account.avatarURL, size: 36)
                Text(account.name ?? "Unknown")
                    .foregroundStyle(.primary)
                Spacer()
                if switchingAccountID == account.id { ProgressView() }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func channelRow(_ channel: YouTubeChannel) -> some View {
        Button {
            auth.selectChannel(channel)
        } label: {
            HStack(spacing: 12) {
                ChannelAvatarView(url: channel.avatarURL, size: 36)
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
