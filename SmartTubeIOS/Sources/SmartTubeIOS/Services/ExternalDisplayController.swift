#if os(iOS)
import SmartTubeIOSCore
import UIKit
import os

private let externalLog = Logger(subsystem: appSubsystem, category: "ExternalDisplay")

/// Owns a black full-screen window on a connected external display (HDMI adapter or
/// AirPlay mirroring). While `container` is non-nil, the TOS player's web-view hosts
/// parent the WKWebView there instead of in the iPad UI, so the TV shows the video
/// full-bleed instead of a mirrored, letterboxed iPad screen.
///
/// Two ways the system hands us the external display:
/// - iOS 17–26: UIKit creates a scene for the role declared in Info.plist
///   (`UIApplicationSceneManifest`) and `ExternalDisplaySceneDelegate` calls `attach(_:)`.
/// - iOS 27+: that scene only exists after the app registers a scene accessory
///   (`View.externalDisplaySceneAccessory()` on the root view); its content,
///   `ExternalDisplayHostView`, calls `attach(container:)`.
@MainActor
@Observable
final class ExternalDisplayController {
    static let shared = ExternalDisplayController()

    /// Full-screen black view on the external display, or nil when none is connected.
    private(set) var container: UIView?
    @ObservationIgnored private var window: UIWindow?

    private init() {}

    /// Black view with a dim idle card (icon + app name), covered by the WKWebView while a
    /// video plays.
    fileprivate func makeContainer() -> UIView {
        let view = UIView()
        view.backgroundColor = .black
        let icon = UIImageView(
            image: UIImage(
                systemName: AppSymbol.tvPlay,
                withConfiguration: UIImage.SymbolConfiguration(pointSize: 96, weight: .thin)))
        let label = UILabel()
        label.text = "SmartTube"
        label.font = .systemFont(ofSize: 40, weight: .light)
        let stack = UIStackView(arrangedSubviews: [icon, label])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 24
        stack.tintColor = .darkGray
        label.textColor = .darkGray
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: view.centerYAnchor),
        ])
        return view
    }

    // iOS 17–26 path (scene delegate).
    func attach(_ scene: UIWindowScene) {
        guard window == nil, container == nil else { return }
        let root = UIViewController()
        root.view = makeContainer()
        let window = UIWindow(windowScene: scene)
        window.rootViewController = root
        window.isHidden = false
        self.window = window
        container = root.view
        let size = scene.screen.bounds.size
        externalLog.notice("external display connected \(Int(size.width))x\(Int(size.height))")
    }

    func detach(_ scene: UIScene) {
        guard scene === window?.windowScene else { return }
        window?.isHidden = true
        window = nil
        container = nil
        externalLog.notice("external display disconnected")
    }

    // iOS 27+ path (scene accessory content).
    /// Several views register the accessory (root view, player cover); whichever the system
    /// presents last wins, and `detach` only clears if it is still the current one.
    fileprivate func attach(container view: UIView) {
        container = view
        externalLog.notice("accessory content attached")
    }

    fileprivate func detach(container view: UIView) {
        guard container === view else { return }
        container = nil
        externalLog.notice("accessory content detached")
    }

    /// The system withdrew the accessory (display unplugged); SwiftUI does not always dismantle
    /// the content view, so drop the container here or the player keeps targeting a dead view.
    fileprivate func accessoryUnavailable() {
        guard window == nil, container != nil else { return }
        container = nil
        externalLog.notice("accessory unavailable — container cleared")
    }
}

/// Scene delegate for `UIWindowScene.SessionRole.windowExternalDisplayNonInteractive`.
@objc(STExternalDisplaySceneDelegate)  // name used by Info.plist UIApplicationSceneManifest
public final class ExternalDisplaySceneDelegate: NSObject, UIWindowSceneDelegate {
    public func scene(
        _ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions
    ) {
        guard let windowScene = scene as? UIWindowScene else { return }
        ExternalDisplayController.shared.attach(windowScene)
    }

    public func sceneDidDisconnect(_ scene: UIScene) {
        ExternalDisplayController.shared.detach(scene)
    }
}

// MARK: - iOS 27 scene accessory

import SwiftUI

extension View {
    /// Registers the external-display scene accessory (iOS 27+). Attach to the root view of
    /// the main WindowGroup. No-op before iOS 27, where Info.plist declares the role instead.
    public func externalDisplaySceneAccessory() -> some View {
        modifier(ExternalDisplaySceneAccessoryModifier())
    }
}

private struct ExternalDisplaySceneAccessoryModifier: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 27, *) {
            content.sceneAccessory {
                ExternalNonInteractiveAccessory {
                    ExternalDisplayHostView().ignoresSafeArea()
                }
                .onAvailabilityChange { isAvailable in
                    if !isAvailable { ExternalDisplayController.shared.accessoryUnavailable() }
                }
            }
        } else {
            content
        }
    }
}

/// The accessory's content: a plain UIView the TOS player's WKWebView gets parented into.
private struct ExternalDisplayHostView: UIViewRepresentable {
    func makeUIView(context: Context) -> UIView {
        let view = ExternalDisplayController.shared.makeContainer()
        ExternalDisplayController.shared.attach(container: view)
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {}

    static func dismantleUIView(_ uiView: UIView, coordinator: ()) {
        ExternalDisplayController.shared.detach(container: uiView)
    }
}
#endif
