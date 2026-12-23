#if os(iOS)
import AuthenticationServices
import UIKit

// MARK: - WebSignInSession
//
// Shows Google's activation page in the system sign-in popup. The popup is always
// Safari-based and shares Safari's cookies, whatever the user's default browser is.
//
// Device Authorization Grant has no redirect, so the popup never completes by itself:
// AuthService polls for the token and SignInView calls `cancel()` once it arrives.

@MainActor
final class WebSignInSession: NSObject, ASWebAuthenticationPresentationContextProviding {

    private var session: ASWebAuthenticationSession?

    /// - Parameter ephemeral: ignore Safari's cookies, so Google asks for an account from scratch.
    func start(url: URL, ephemeral: Bool = false) {
        cancel()
        // `@Sendable` keeps the closure from inheriting @MainActor isolation: the system may
        // call it on a background queue, where an isolated closure traps.
        let newSession = ASWebAuthenticationSession(url: url, callbackURLScheme: nil) { @Sendable _, _ in
            authLog.notice("Sign-in popup closed")
        }
        newSession.prefersEphemeralWebBrowserSession = ephemeral
        newSession.presentationContextProvider = self
        session = newSession
        if !newSession.start() {
            authLog.error("Sign-in popup could not be presented")
            session = nil
        }
    }

    func cancel() {
        session?.cancel()
        session = nil
    }

    // AuthenticationServices calls this on the main thread.
    nonisolated func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        MainActor.assumeIsolated {
            let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            let scene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
            return scene?.keyWindow ?? scene?.windows.first ?? ASPresentationAnchor()
        }
    }
}
#endif
