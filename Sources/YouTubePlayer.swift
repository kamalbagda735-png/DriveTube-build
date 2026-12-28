import SwiftUI
import WebKit
import UIKit

struct OfficialYouTubePlayer: UIViewRepresentable {
    let videoID: String
    func makeCoordinator() -> Coordinator { Coordinator() }
    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.allowsAirPlayForMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = .all
        let view = WKWebView(frame: .zero, configuration: config)
        view.navigationDelegate = context.coordinator
        view.isOpaque = false
        view.backgroundColor = .black
        view.scrollView.isScrollEnabled = false
        return view
    }
    func updateUIView(_ view: WKWebView, context: Context) {
        guard context.coordinator.loadedID != videoID, YouTubeEntry.videoID(from: videoID) == videoID else { return }
        context.coordinator.loadedID = videoID
        // Use Google's documented header-based client identification for an iOS embedded player.
        var request = URLRequest(url: URL(string: "https://www.youtube.com/embed/\(videoID)?playsinline=1")!)
        let appID = (Bundle.main.bundleIdentifier ?? "com.drivetube.personal").lowercased()
        request.setValue("https://\(appID)", forHTTPHeaderField: "Referer")
        view.load(request)
    }
    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        // Never leave a YouTube player running invisibly behind another view.
        uiView.stopLoading()
        if let blank = URL(string: "about:blank") { uiView.load(URLRequest(url: blank)) }
    }
    final class Coordinator: NSObject, WKNavigationDelegate {
        var loadedID: String?
        func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            if action.navigationType == .linkActivated, let url = action.request.url,
               ["http", "https"].contains(url.scheme ?? "") {
                UIApplication.shared.open(url)
                decisionHandler(.cancel)
            } else { decisionHandler(.allow) }
        }
    }
}
