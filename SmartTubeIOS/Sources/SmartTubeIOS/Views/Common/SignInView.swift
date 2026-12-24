import CoreImage
import CoreImage.CIFilterBuiltins
import SwiftUI

#if os(macOS)
import AppKit
#endif

// MARK: - SignInView
//
// Google Device Authorization Grant sign-in UI (mirrors Android's equivalent).
// iOS opens Google's page in a Safari popup with the code filled in, and closes it once
// AuthService has the token. A QR code remains available for signing in on another device.

public struct SignInView: View {
    @Environment(AuthService.self) private var auth
    @Environment(\.dismiss) private var dismiss
    @State private var showError = false
    #if os(iOS)
    @State private var webSession = WebSignInSession()
    @State private var didAutoOpen = false
    #endif

    public init() {}

    public var body: some View {
        #if os(tvOS)
        tvBody
        #else
        NavigationStack {
            Group {
                if let info = auth.pendingActivation {
                    activationView(info: info)
                } else {
                    loadingView
                }
            }
            .navigationTitle("Sign In")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        auth.cancelSignIn()
                        dismiss()
                    }
                }
            }
            .alert("Sign-In Failed", isPresented: $showError, presenting: auth.error) { _ in
                Button("Try Again") { Task { await auth.beginSignIn() } }
                Button("Cancel", role: .cancel) { auth.error = nil }
            } message: { err in
                Text(err.localizedDescription)
            }
            .onChange(of: auth.error == nil ? 0 : 1) { _, hasError in
                if hasError == 1 { showError = true }
            }
        }
        .task {
            await auth.beginSignIn()
        }
        #if os(iOS)
        .onChange(of: auth.pendingActivation?.userCode) { _, _ in
            // The code was used, denied, cancelled or replaced, so an open popup is stale.
            webSession.cancel()
            if let info = auth.pendingActivation, !didAutoOpen {
                didAutoOpen = true
                openActivationPage(info: info)
            }
        }
        #endif
        .onChange(of: auth.isSignedIn) { _, signedIn in
            guard signedIn else { return }
            #if os(iOS)
            webSession.cancel()
            #endif
            dismiss()
        }
        #endif
    }

    #if os(tvOS)
    /// Full-screen tvOS sign-in layout — two-column, 10-foot-UI friendly.
    private var tvBody: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.opacity(0.85).ignoresSafeArea()

            if let info = auth.pendingActivation {
                tvActivationView(info: info)
            } else {
                tvLoadingView
            }

            Button {
                auth.cancelSignIn()
                dismiss()
            } label: {
                Label("Cancel", systemImage: "xmark")
                    .font(.headline)
            }
            .padding(40)
        }
        .alert("Sign-In Failed", isPresented: $showError, presenting: auth.error) { _ in
            Button("Try Again") { Task { await auth.beginSignIn() } }
            Button("Cancel", role: .cancel) { auth.error = nil }
        } message: { err in
            Text(err.localizedDescription)
        }
        .onChange(of: auth.error == nil ? 0 : 1) { _, hasError in
            if hasError == 1 { showError = true }
        }
        .task { await auth.beginSignIn() }
        .onChange(of: auth.isSignedIn) { _, signedIn in
            if signedIn { dismiss() }
        }
    }

    private var tvLoadingView: some View {
        VStack(spacing: 24) {
            ProgressView().controlSize(.large)
            Text("Connecting to Google…")
                .font(.title3)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func tvActivationView(info: AuthService.ActivationInfo) -> some View {
        HStack(alignment: .center, spacing: 80) {
            // Left column: instructions + code + countdown
            VStack(alignment: .leading, spacing: 32) {
                VStack(alignment: .leading, spacing: 12) {
                    Image(systemName: AppSymbol.tvMediabox)
                        .font(.system(size: 56))
                        .foregroundStyle(.red)

                    Text("Sign in to SmartTube")
                        .font(.largeTitle).fontWeight(.bold)

                    Text("On any device, open the link below and enter the code.")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Go to:")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    Text(info.verificationURL.absoluteString)
                        .font(.title3).fontWeight(.semibold)
                        .foregroundStyle(.blue)
                }

                Text(info.userCode)
                    .font(.system(size: 56, weight: .bold, design: .monospaced))
                    .tracking(10)
                    .padding(.vertical, 20)
                    .padding(.horizontal, 32)
                    .background(Color.secondary.opacity(0.15))
                    .clipShape(RoundedRectangle(cornerRadius: 16))

                CountdownView(expiresAt: info.expiresAt) {
                    Task { await auth.beginSignIn() }
                }

                HStack(spacing: 12) {
                    ProgressView()
                    Text("Waiting for authorisation…")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            // Right column: QR code
            VStack(spacing: 16) {
                QRCodeView(content: info.prefilledURL.absoluteString)
                    .frame(width: 280, height: 280)
                    .padding(16)
                    .background(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 20))

                Text("Scan to open activation page")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(60)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    #endif

    // MARK: - Loading screen

    private var loadingView: some View {
        VStack(spacing: 16) {
            ProgressView()
                .controlSize(.large)
            Text("Connecting to Google…")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Activation screen

    #if !os(tvOS)
    /// Opens the activation page with the code filled in, in Safari rather than the default
    /// browser: other browsers may not keep the user's Google session.
    private func openActivationPage(info: AuthService.ActivationInfo) {
        #if os(iOS)
        webSession.start(url: info.prefilledURL)
        #elseif os(macOS)
        // Not ASWebAuthenticationSession: on macOS it uses the default browser, and it
        // crashed here when the user closed Safari.
        let workspace = NSWorkspace.shared
        guard let safari = workspace.urlForApplication(withBundleIdentifier: "com.apple.Safari") else {
            workspace.open(info.prefilledURL)
            return
        }
        workspace.open([info.prefilledURL], withApplicationAt: safari, configuration: NSWorkspace.OpenConfiguration())
        #endif
    }

    private func activationView(info: AuthService.ActivationInfo) -> some View {
        ScrollView {
            VStack(spacing: 28) {
                Spacer(minLength: 20)

                Image(systemName: AppSymbol.tvMediabox)
                    .font(.system(size: 64))
                    .foregroundStyle(.red)

                VStack(spacing: 6) {
                    Text("Sign in to SmartTube")
                        .font(.title2).fontWeight(.bold)
                    Text(
                        "On this device, tap the button below — the sign-in page opens with your code already filled in."
                    )
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                }

                Button {
                    openActivationPage(info: info)
                } label: {
                    Text("Sign in with Google")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)

                #if os(iOS)
                Button("Use a different account") {
                    webSession.start(url: info.prefilledURL, ephemeral: true)
                }
                .font(.subheadline)
                #endif

                VStack(spacing: 8) {
                    ProgressView()
                    Text("Waiting for authorisation…")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                DisclosureGroup("Or scan from another device") {
                    otherDeviceView(info: info)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 16)
                }
                .font(.subheadline)

                // Outside the disclosure group: it also renews an expired code.
                CountdownView(expiresAt: info.expiresAt) {
                    Task { await auth.beginSignIn() }
                }
                .id(info.userCode)

                Spacer(minLength: 20)
            }
            .padding()
        }
    }

    /// QR code and typed code, for signing in from a second device.
    private func otherDeviceView(info: AuthService.ActivationInfo) -> some View {
        VStack(spacing: 20) {
            QRCodeView(content: info.prefilledURL.absoluteString)
                .frame(width: 180, height: 180)
                .padding(8)
                .background(.white)
                .clipShape(RoundedRectangle(cornerRadius: 12))

            Text(info.userCode)
                .font(.system(size: 34, weight: .bold, design: .monospaced))
                .tracking(4)
                .lineLimit(1)
                .minimumScaleFactor(0.5)

            Button {
                #if os(iOS)
                UIPasteboard.general.string = info.userCode
                #elseif os(macOS)
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(info.userCode, forType: .string)
                #endif
            } label: {
                Label("Copy Code", systemImage: AppSymbol.copyDoc)
            }
            .buttonStyle(.bordered)
        }
    }
    #endif
}

// MARK: - QRCodeView

struct QRCodeView: View {
    let content: String

    var body: some View {
        if let img = makeQRImage() {
            GeometryReader { geo in
                img
                    .interpolation(.none)
                    .resizable()
                    .scaledToFit()
                    .frame(width: geo.size.width, height: geo.size.height)
            }
        } else {
            Image(systemName: AppSymbol.qrcode)
                .resizable()
                .scaledToFit()
                .foregroundStyle(.secondary)
        }
    }

    private func makeQRImage() -> Image? {
        let filter = CIFilter.qrCodeGenerator()
        filter.correctionLevel = "M"
        guard let data = content.data(using: .utf8) else { return nil }
        filter.message = data

        guard let ciImage = filter.outputImage else { return nil }

        // Scale up so the QR is crisp at any display size
        let scale = CGAffineTransform(scaleX: 10, y: 10)
        let scaled = ciImage.transformed(by: scale)

        let context = CIContext()
        guard let cgImage = context.createCGImage(scaled, from: scaled.extent) else { return nil }

        #if os(macOS)
        let nsImage = NSImage(cgImage: cgImage, size: .zero)
        return Image(nsImage: nsImage)
        #else
        let uiImage = UIImage(cgImage: cgImage)
        return Image(uiImage: uiImage)
        #endif
    }
}

// MARK: - CountdownView

private struct CountdownView: View {
    let expiresAt: Date
    let onExpired: () -> Void

    @State private var remaining: TimeInterval = 0

    var body: some View {
        Group {
            if remaining > 0 {
                Label(timeString, systemImage: AppSymbol.clock)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Text("Code expired")
                    .font(.caption)
                    .foregroundStyle(.red)
            }
        }
        .task {
            remaining = max(0, expiresAt.timeIntervalSinceNow)
            while remaining > 0 {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled else { return }
                remaining = max(0, expiresAt.timeIntervalSinceNow)
            }
            // Give an in-flight poll (e.g. fired by handleForeground on app return)
            // a few seconds to complete before creating a new device code.
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled else { return }
            onExpired()
        }
    }

    private var timeString: String {
        let mins = Int(remaining) / 60
        let secs = Int(remaining) % 60
        let fmt = String(localized: "Code expires in %d:%02d", bundle: .module)
        return String(format: fmt, mins, secs)
    }
}
