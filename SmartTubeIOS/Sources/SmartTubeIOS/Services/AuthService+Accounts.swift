import Foundation
import SmartTubeIOSCore

#if canImport(WebKit)
import WebKit
#endif

extension AuthService {

    // MARK: - Multiple Google accounts
    //
    // One account is active and lives in the AuthService properties. The others are kept in
    // `otherAccounts`. Only refresh tokens are saved: the access token of an account is
    // requested when it becomes active.

    /// The active account in its saved form; nil when signed out.
    private var activeAccount: SavedAccount? {
        guard isSignedIn, let refreshToken else { return nil }
        return SavedAccount(
            refreshToken: refreshToken, gaiaId: gaiaId, name: accountName, avatarURL: accountAvatarURL,
            pageId: activePageId)
    }

    /// Makes a saved account the active one. The current account stays signed in.
    /// Throws, leaving the current account active, when Google can't be reached or rejects the login.
    public func switchAccount(to account: SavedAccount) async throws {
        let creds = await credentialsFetcher.credentials()
        do {
            _ = try await requestAccessToken(refreshToken: account.refreshToken, creds: creds)
        } catch AuthError.refreshTokenRejected {
            setOtherAccounts(otherAccounts.filter { $0.id != account.id })
            throw AuthError.refreshTokenRejected
        }
        // The user may have signed out or switched while the request was running.
        guard otherAccounts.contains(where: { $0.id == account.id }) else { return }
        makeActive(account)
        loadActiveAccount()
    }

    /// Replaces the active account with `account` and keeps the previous one in `otherAccounts`.
    ///
    /// The access token is left empty rather than set directly: the feeds reload when a token
    /// appears, so they must first see the old one go away.
    func makeActive(_ account: SavedAccount) {
        setOtherAccounts(SavedAccount.inactive(otherAccounts, replacing: activeAccount, with: account))
        tokenRefreshTask?.cancel()
        accessToken = nil
        tokenExpiry = Date()
        refreshToken = account.refreshToken
        gaiaId = account.gaiaId
        sapisid = nil
        accountName = account.name
        accountAvatarURL = account.avatarURL
        channels = []
        isSignedIn = true
        saveToKeychain()
        Task { await tokenManager.setSAPISID(nil) }
        removeLoginCookies()
        setActivePageId(account.pageId)
    }

    /// Requests the access token and account details after `makeActive`.
    func loadActiveAccount() {
        Task {
            do { try await fetchUserInfo() } catch {
                authLog.error("loadActiveAccount() failed: \(String(describing: error))")
            }
            await fetchYouTubeWebCookies()
        }
    }

    func setOtherAccounts(_ accounts: [SavedAccount]) {
        otherAccounts = accounts
        Task { await tokenManager.setOtherAccounts(accounts) }
    }

    /// Removes Google login cookies, so the embedded player doesn't keep using the previous
    /// account. Consent and visitor cookies stay.
    private func removeLoginCookies() {
        let isLoginCookie: @Sendable (HTTPCookie) -> Bool = { cookie in
            cookie.name.contains("SID") || cookie.name == "LOGIN_INFO" || cookie.name.hasSuffix("YT_TVFAS")
        }
        for cookie in HTTPCookieStorage.shared.cookies ?? [] where isLoginCookie(cookie) {
            HTTPCookieStorage.shared.deleteCookie(cookie)
        }
        #if canImport(WebKit)
        Task {
            let store = WKWebsiteDataStore.default().httpCookieStore
            for cookie in await store.allCookies() where isLoginCookie(cookie) {
                await store.deleteCookie(cookie)
            }
        }
        #endif
    }
}
