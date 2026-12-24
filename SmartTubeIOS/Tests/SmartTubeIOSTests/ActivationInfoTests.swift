import Foundation
import Testing

@testable import SmartTubeIOS

@Suite("Sign-in activation URL")
struct ActivationInfoTests {

    private func prefilled(_ url: String) throws -> String {
        let info = AuthService.ActivationInfo(
            userCode: "ABCD-1234",
            verificationURL: try #require(URL(string: url)),
            expiresAt: .distantFuture
        )
        return info.prefilledURL.absoluteString
    }

    @Test("appends the user code")
    func appendsUserCode() throws {
        #expect(try prefilled("https://www.google.com/device") == "https://www.google.com/device?user_code=ABCD-1234")
    }

    @Test("keeps existing query items")
    func keepsExistingQuery() throws {
        #expect(try prefilled("https://yt.be/activate?hl=en") == "https://yt.be/activate?hl=en&user_code=ABCD-1234")
    }
}
