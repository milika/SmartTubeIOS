import Foundation

// MARK: - SavedAccount

/// A signed-in Google account that is not the active one. Stored in the Keychain by `TokenManager`.
public struct SavedAccount: Codable, Sendable, Equatable, Identifiable {
    public let id: UUID
    public let refreshToken: String
    /// Numeric Google account ID, when known. Used to recognize an account that is added twice.
    public let gaiaId: String?
    public let name: String?
    public let avatarURL: URL?
    /// Brand Account that was selected when the account was last active.
    public let pageId: String?

    public init(
        id: UUID = UUID(), refreshToken: String, gaiaId: String?, name: String?, avatarURL: URL?, pageId: String?
    ) {
        self.id = id
        self.refreshToken = refreshToken
        self.gaiaId = gaiaId
        self.name = name
        self.avatarURL = avatarURL
        self.pageId = pageId
    }

    public func isSameAccount(as other: SavedAccount) -> Bool {
        if let gaiaId, let otherId = other.gaiaId { return gaiaId == otherId }
        return refreshToken == other.refreshToken
    }

    /// The inactive accounts after `new` replaces `current` as the active one.
    public static func inactive(
        _ accounts: [SavedAccount], replacing current: SavedAccount?, with new: SavedAccount
    ) -> [SavedAccount] {
        ([current].compactMap { $0 } + accounts).reduce(into: []) { result, account in
            guard !account.isSameAccount(as: new), !result.contains(where: account.isSameAccount) else { return }
            result.append(account)
        }
    }

    /// The account ID (`sub` claim) of an OpenID Connect token received directly from Google.
    public static func gaiaId(fromIDToken token: String) -> String? {
        let parts = token.split(separator: ".")
        guard parts.count == 3 else { return nil }
        var payload = parts[1].replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        payload += String(repeating: "=", count: (4 - payload.count % 4) % 4)
        guard let data = Data(base64Encoded: payload),
            let claims = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else { return nil }
        return claims["sub"] as? String
    }
}
