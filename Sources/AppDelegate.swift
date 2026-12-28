import UIKit
import SwiftUI
import CarPlay
import Combine

@main final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool { true }
}

final class PhoneSceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: windowScene)
        window.rootViewController = UIHostingController(rootView: RootView())
        self.window = window
        window.makeKeyAndVisible()
    }
}

// An optional, entitlement-gated CarPlay template prototype.
// It deliberately excludes YouTube playback: the official embedded WebView cannot
// be inserted in a CarPlay template or passed off to AVPlayer as a direct stream.
@MainActor final class CarPlaySceneDelegate: UIResponder, CPTemplateApplicationSceneDelegate {
    private var controller: CPInterfaceController?
    private var observation: AnyCancellable?
    private var routeObservation: NSKeyValueObservation?
    private var selectionObservation: AnyCancellable?
    private let native = NativeVideoStore.shared

    func templateApplicationScene(_ templateApplicationScene: CPTemplateApplicationScene,
                                  didConnect interfaceController: CPInterfaceController) {
        controller = interfaceController
        native.carPlayStatus = "Template scene connected. Video output is not verified."
        showLibrary()
        routeObservation = native.player.observe(\.isExternalPlaybackActive, options: [.new]) { [weak self] _, _ in
            Task { @MainActor in self?.showLibrary() }
        }
        selectionObservation = native.$currentID.dropFirst().sink { [weak self] _ in
            Task { @MainActor in self?.showLibrary() }
        }
        observation = native.$entries.dropFirst().sink { [weak self] _ in
            Task { @MainActor in self?.showLibrary() }
        }
    }
    func templateApplicationScene(_ templateApplicationScene: CPTemplateApplicationScene,
                                  didDisconnectInterfaceController interfaceController: CPInterfaceController) {
        observation = nil; routeObservation = nil; selectionObservation = nil; controller = nil; native.stop()
        native.carPlayStatus = "CarPlay test scene disconnected."
    }
    private func showLibrary() {
        guard let controller = controller else { return }
        let compatibility = CPListItem(text: "Video compatibility test", detailText: "Parked use only • Video output not verified")
        compatibility.isEnabled = false
        let status = CPListSection(items: [compatibility])
        let external = native.player.isExternalPlaybackActive
        let previous = CPListItem(text: "Previous", detailText: "Personal video queue", image: UIImage(systemName: "backward.end.fill"))
        let next = CPListItem(text: "Next", detailText: "Personal video queue", image: UIImage(systemName: "forward.end.fill"))
        previous.isEnabled = external && native.canPrevious
        next.isEnabled = external && native.canNext
        previous.handler = { [weak self] _, completion in
            Task { @MainActor in
                if let self = self, self.native.player.isExternalPlaybackActive { self.native.previous(); self.showLibrary() }
                completion()
            }
        }
        next.handler = { [weak self] _, completion in
            Task { @MainActor in
                if let self = self, self.native.player.isExternalPlaybackActive { self.native.next(); self.showLibrary() }
                completion()
            }
        }
        let controls = CPListSection(items: [previous, next])
        let rows = native.entries.map { video -> CPListItem in
            let item = CPListItem(text: video.title, detailText: "Native video • AirPlay test content")
            // The prototype is safe-by-default: it does not initiate playback from
            // an unverified host. Playback and the real video presentation are
            // not claimed until supported hardware and Apple approval are verified.
            item.isEnabled = false
            return item
        }
        let fallback = CPListItem(text: "No personal videos", detailText: "Import permitted videos on your iPhone.")
        fallback.isEnabled = false
        let root = CPListTemplate(title: "DriveTube Test", sections: [status, controls, CPListSection(items: rows.isEmpty ? [fallback] : rows)])
        controller.setRootTemplate(root, animated: false, completion: nil)
    }
}
