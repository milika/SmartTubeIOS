import Foundation
import Testing

@testable import SmartTubeIOSCore

@Suite("Saved accounts")
struct SavedAccountTests {

    private func account(_ token: String, gaiaId: String?) -> SavedAccount {
        SavedAccount(refreshToken: token, gaiaId: gaiaId, name: token, avatarURL: nil, pageId: nil)
    }

    @Test("switching keeps the previous account and removes the new one from the list")
    func switching() {
        let first = account("a", gaiaId: "1")
        let second = account("b", gaiaId: "2")
        let third = account("c", gaiaId: "3")
        #expect(SavedAccount.inactive([second, third], replacing: first, with: second) == [first, third])
    }

    @Test("signing in to the active account again does not duplicate it")
    func addingActiveAccountAgain() {
        let old = account("old", gaiaId: "1")
        let new = account("new", gaiaId: "1")
        #expect(SavedAccount.inactive([], replacing: old, with: new).isEmpty)
    }

    @Test("without an account ID, accounts are compared by token")
    func unknownAccountID() {
        let unknown = account("a", gaiaId: nil)
        let known = account("b", gaiaId: "2")
        #expect(SavedAccount.inactive([], replacing: unknown, with: known) == [unknown])
        #expect(SavedAccount.inactive([unknown], replacing: known, with: account("a", gaiaId: nil)) == [known])
    }

    @Test("reads the account ID from an ID token")
    func gaiaIdFromIDToken() {
        let payload = Data(#"{"sub":"12345"}"#.utf8).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        #expect(SavedAccount.gaiaId(fromIDToken: "header.\(payload).signature") == "12345")
        #expect(SavedAccount.gaiaId(fromIDToken: "not a token") == nil)
    }

    @Test("saved accounts survive a new TokenManager and are removed by clearToken")
    func keychainRoundtrip() async {
        let service = "test-tm-accounts-\(UUID().uuidString)"
        let manager = TokenManager(keychainService: service)
        let accounts = [account("a", gaiaId: "1")]
        await manager.setOtherAccounts(accounts)
        #expect(TokenManager(keychainService: service).initialSnapshot.otherAccounts == accounts)
        await manager.clearToken()
        #expect(TokenManager(keychainService: service).initialSnapshot.otherAccounts.isEmpty)
    }
}
