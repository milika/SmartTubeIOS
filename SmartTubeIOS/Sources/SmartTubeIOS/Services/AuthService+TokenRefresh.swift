import Foundation
import SmartTubeIOSCore

extension AuthService {

    // MARK: - Token refresh

    /// Refreshes the active account's access token. Signs the account out if Google rejects it.
    func refreshAccessToken(refreshToken: String, creds: YouTubeClientCredentials) async throws {
        do {
            let json = try await requestAccessToken(refreshToken: refreshToken, creds: creds)
            // Another account may have become active while the request was running.
            guard self.refreshToken == refreshToken else { throw CancellationError() }
            accessToken = json["access_token"] as? String
            if let exp = json["expires_in"] as? TimeInterval {
                tokenExpiry = Date().addingTimeInterval(exp - 60)
            }
            if gaiaId == nil, let idToken = json["id_token"] as? String {
                gaiaId = SavedAccount.gaiaId(fromIDToken: idToken)
            }
        } catch AuthError.refreshTokenRejected {
            guard self.refreshToken == refreshToken else { throw CancellationError() }
            authLog.error("refreshAccessToken: permanent failure, signing out")
            signOut()
            throw AuthError.tokenExchangeFailed
        }
        isSignedIn = accessToken != nil
        saveToKeychain()
        scheduleProactiveRefresh()
    }

    /// Requests an access token without changing any state.
    /// Throws `refreshTokenRejected` when the refresh token can no longer be used.
    func requestAccessToken(refreshToken: String, creds: YouTubeClientCredentials) async throws -> [String: Any] {
        var req = URLRequest(url: Self.tokenURL)
        req.httpMethod = "POST"
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        req.httpBody = formEncode([
            "refresh_token": refreshToken,
            "client_id": creds.clientId,
            "client_secret": creds.clientSecret,
            "grant_type": "refresh_token",
        ])

        let (data, response) = try await URLSession.shared.data(for: req)
        let statusCode = (response as? HTTPURLResponse)?.statusCode ?? 0

        // Detect permanent refresh-token failures (revoked, expired, invalid credentials).
        // Google returns HTTP 400/401 with {"error":"invalid_grant"} or "invalid_client".
        if (statusCode == 400 || statusCode == 401),
            let errJson = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let oauthError = errJson["error"] as? String,
            ["invalid_grant", "invalid_client", "unauthorized_client"].contains(oauthError)
        {
            authLog.error("requestAccessToken: refresh token rejected (\(oauthError))")
            throw AuthError.refreshTokenRejected
        }

        guard (200..<300).contains(statusCode),
            let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else { throw AuthError.tokenExchangeFailed }
        return json
    }
}
