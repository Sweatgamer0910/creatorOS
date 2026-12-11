//
//  WebShell.swift
//  CreatorOS
//
//  Owns one WKWebView running a route of the CreatorOS web app (each tab,
//  and the settings sheet, gets its own), and decides what happens on
//  every navigation: stay in the app, open in a Safari sheet, hand off to
//  another app (Mail, Phone), or show a native notice.
//

import Combine
import Foundation
import Network
import SafariServices
import SwiftUI
import UIKit
import WebKit

final class WebShell: NSObject, ObservableObject {

    /// A page that couldn't load. Drives the full-screen connection screen.
    struct LoadFailure: Equatable {
        let title: String
        let message: String
        /// True when the phone itself has no connection, so the shell can
        /// retry on its own as soon as it's back online.
        let isOffline: Bool
    }

    /// A native alert the shell needs to show.
    struct Notice: Equatable {
        let title: String
        let message: String
    }

    // MARK: State the SwiftUI layer renders

    /// 0...1 progress of the current full page load.
    @Published private(set) var progress: Double = 0
    @Published private(set) var isLoading = false
    /// Becomes true when the first page starts arriving from the server.
    @Published private(set) var hasCommittedFirstPage = false
    /// Becomes true once the first page has finished loading. Either one is
    /// the cue for the launch screen to get out of the way (see ContentView).
    @Published private(set) var hasLoadedFirstPage = false
    @Published private(set) var failure: LoadFailure?
    @Published private(set) var notice: Notice?
    /// Bound to the alert; SwiftUI sets it back to false when it's dismissed.
    @Published var isShowingNotice = false {
        didSet {
            if oldValue, !isShowingNotice {
                noticeDismissed()
            }
        }
    }

    let webView: WKWebView

    private let startURL: URL
    private var observations: [NSKeyValueObservation] = []
    private var urlToRetry: URL?
    private var reloadAfterNotice = false
    private var hasStartedLoading = false
    private let pathMonitor = NWPathMonitor()

    /// Doesn't load anything yet: call `loadIfNeeded()` when the page is
    /// first shown.
    init(startURL: URL) {
        self.startURL = startURL

        let configuration = WKWebViewConfiguration()
        // The default store keeps cookies on disk, so you stay signed in
        // between launches exactly like in Safari. Every shell uses it, so
        // signing in on one tab signs in all of them.
        configuration.websiteDataStore = .default()
        configuration.allowsInlineMediaPlayback = true
        configuration.applicationNameForUserAgent = AppConfig.userAgentSuffix
        configuration.userContentController.addUserScript(WebShell.makeNativeFeelScript())
        configuration.userContentController.addUserScript(WebShell.makeHideWebNavScript())

        webView = WKWebView(frame: .zero, configuration: configuration)
        super.init()

        configureWebView()
        observeWebView()
        watchConnectivity()
    }

    // MARK: Actions

    /// Loads the start page the first time it's shown, so tabs the user
    /// never opens don't cost a page load at launch.
    func loadIfNeeded() {
        guard !hasStartedLoading else { return }
        hasStartedLoading = true
        load(startURL)
    }

    func load(_ url: URL) {
        webView.load(URLRequest(url: url))
    }

    /// "Try Again" on the connection screen.
    func retry() {
        failure = nil
        load(urlToRetry ?? webView.url ?? startURL)
    }

    private func noticeDismissed() {
        if reloadAfterNotice {
            reloadAfterNotice = false
            // The site's sign-in button is left spinning when its redirect
            // gets cancelled; a reload puts the page back to normal.
            webView.reload()
        }
    }

    // MARK: Setup

    private func configureWebView() {
        webView.navigationDelegate = self
        webView.uiDelegate = self

        // Edge swipes go back and forward through the site's history, like a
        // native navigation stack.
        webView.allowsBackForwardNavigationGestures = true
        // No link-preview popups on press-and-hold.
        webView.allowsLinkPreview = false

        // Paint the brand background before the first page arrives, so there
        // is never a white flash.
        webView.isOpaque = false
        webView.backgroundColor = UIColor(Theme.Palette.background)
        webView.scrollView.backgroundColor = UIColor(Theme.Palette.background)

        // The web view sits between the native navigation bar and tab bar,
        // and the site sets viewport-fit=cover and handles any remaining
        // safe-area insets itself. Letting iOS add its own on top would
        // double them.
        webView.scrollView.contentInsetAdjustmentBehavior = .never

        let refreshControl = UIRefreshControl()
        refreshControl.tintColor = UIColor(Theme.Palette.textMuted)
        refreshControl.addTarget(self, action: #selector(handlePullToRefresh), for: .valueChanged)
        webView.scrollView.refreshControl = refreshControl

        #if DEBUG
        // Lets Safari's Develop menu on the Mac inspect the app's web view
        // (console, network, elements) in debug builds.
        webView.isInspectable = true
        #endif
    }

    private func observeWebView() {
        // WebKit reports both of these on the main thread.
        observations = [
            webView.observe(\.estimatedProgress, options: [.new]) { [weak self] webView, _ in
                MainActor.assumeIsolated {
                    self?.progress = webView.estimatedProgress
                }
            },
            webView.observe(\.isLoading, options: [.new]) { [weak self] webView, _ in
                MainActor.assumeIsolated {
                    self?.isLoading = webView.isLoading
                }
            },
        ]
    }

    /// Reloads on its own when the connection comes back while the offline
    /// screen is showing.
    private func watchConnectivity() {
        pathMonitor.pathUpdateHandler = { @Sendable [weak self] path in
            guard path.status == .satisfied, let shell = self else { return }
            Task { @MainActor in
                shell.retryAfterReconnect()
            }
        }
        pathMonitor.start(queue: DispatchQueue(label: "com.creatoros.ios.connectivity"))
    }

    private func retryAfterReconnect() {
        guard failure?.isOffline == true else { return }
        retry()
    }

    @objc private func handlePullToRefresh() {
        if webView.url == nil {
            load(startURL)
        } else {
            webView.reload()
        }
    }

    /// Small tweaks that make the site feel like an app rather than a page in
    /// a browser. Nothing here changes the site's layout or design.
    private static func makeNativeFeelScript() -> WKUserScript {
        let source = """
        (function () {
          // Remove the grey flash WebKit draws over tapped links and buttons,
          // and the press-and-hold link menu.
          var style = document.createElement('style');
          style.textContent =
            '* { -webkit-tap-highlight-color: transparent; }' +
            'a, img { -webkit-touch-callout: none; }';
          document.head.appendChild(style);

          // Apps don't pinch-zoom. Lock the page scale, and re-apply it if
          // the site replaces its viewport tag while navigating.
          function lockZoom() {
            var meta = document.querySelector('meta[name="viewport"]');
            if (!meta) return;
            var content = meta.getAttribute('content') || '';
            if (content.indexOf('maximum-scale') === -1) {
              meta.setAttribute('content', content + ', maximum-scale=1, user-scalable=no');
            }
          }
          lockZoom();
          new MutationObserver(lockZoom).observe(document.head, {
            childList: true,
            subtree: true,
            attributes: true,
            attributeFilter: ['content']
          });
        })();
        """
        return WKUserScript(source: source, injectionTime: .atDocumentEnd, forMainFrameOnly: true)
    }

    /// Hides the site's own mobile bottom tab bar, because the app's native
    /// tab bar replaces it. That bar is the narrow-viewport branch of
    /// src/components/NotchNav.tsx: a div with the Tailwind classes
    /// "fixed bottom-0 left-0 right-0 z-50 flex items-stretch justify-around".
    /// It has no id or data attribute, so this matches those classes. If the
    /// site changes them, update the selector here (better: give the bar a
    /// stable data attribute in NotchNav.tsx and match that instead).
    private static func makeHideWebNavScript() -> WKUserScript {
        let source = """
        (function () {
          var style = document.createElement('style');
          style.id = 'creatoros-ios-hide-web-nav';
          style.textContent =
            'div.fixed.bottom-0.left-0.right-0.z-50.justify-around { display: none !important; }';
          document.head.appendChild(style);
        })();
        """
        return WKUserScript(source: source, injectionTime: .atDocumentEnd, forMainFrameOnly: true)
    }

    // MARK: Routing

    private enum Destination {
        /// Load inside the app's web view.
        case inApp
        /// Open in a Safari sheet over the app (other websites).
        case safariSheet
        /// Hand to another app: mailto:, tel:, sms:, App Store links.
        case otherApp
        /// Google's OAuth page, which refuses to load in embedded web views.
        case googleSignIn
    }

    private func destination(for url: URL) -> Destination {
        guard let scheme = url.scheme?.lowercased() else { return .inApp }
        switch scheme {
        case "http", "https":
            let host = url.host?.lowercased() ?? ""
            if AppConfig.isAppHost(host) || AppConfig.inAppAuthHosts.contains(host) {
                return .inApp
            }
            if AppConfig.googleAuthHosts.contains(host) {
                return url.path.lowercased().contains("oauth") ? .googleSignIn : .safariSheet
            }
            return .safariSheet
        case "about", "data", "blob", "javascript":
            return .inApp
        default:
            return .otherApp
        }
    }

    /// Routes a URL that the page wanted to open in a new window or tab.
    private func openFromNewWindowRequest(_ url: URL) {
        switch destination(for: url) {
        case .inApp:
            // Never navigate the app away to about:blank or a data: URL.
            if let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https" {
                load(url)
            }
        case .safariSheet:
            presentSafari(url)
        case .otherApp:
            handOff(url, userTapped: false)
        case .googleSignIn:
            showGoogleSignInNotice()
        }
    }

    /// Opens mailto:, tel:, App Store links and the like in their own app.
    private func handOff(_ url: URL, userTapped: Bool) {
        let scheme = url.scheme?.lowercased() ?? ""
        guard userTapped || AppConfig.handOffSchemes.contains(scheme) else { return }
        UIApplication.shared.open(url)
    }

    private func presentSafari(_ url: URL) {
        let safari = SFSafariViewController(url: url)
        safari.preferredControlTintColor = UIColor(Theme.Palette.accent)
        safari.dismissButtonStyle = .close
        if !present(safari) {
            UIApplication.shared.open(url)
        }
    }

    private func showGoogleSignInNotice() {
        guard !isShowingNotice else { return }
        reloadAfterNotice = true
        notice = Notice(
            title: "Google sign-in isn't available in the app yet",
            message: "Google blocks its sign-in page inside apps that display websites, so this test build can't use it. Sign in with email and password or Discord instead. To connect YouTube, use creatoros.onl in Safari, and your data will show up here too."
        )
        isShowingNotice = true
    }

    /// Presents a view controller over whatever is on screen. Returns false
    /// if there's nothing to present from yet.
    @discardableResult
    private func present(_ viewController: UIViewController) -> Bool {
        guard var top = webView.window?.rootViewController else { return false }
        while let presented = top.presentedViewController {
            top = presented
        }
        guard !top.isBeingDismissed else { return false }
        top.present(viewController, animated: true)
        return true
    }

    // MARK: Errors

    private func handle(_ error: Error) {
        webView.scrollView.refreshControl?.endRefreshing()
        let nsError = error as NSError

        // Not real failures: a newer navigation replaced this one, or the
        // shell cancelled it on purpose (external link, Google sign-in).
        if nsError.domain == NSURLErrorDomain, nsError.code == NSURLErrorCancelled { return }
        // WebKitErrorDomain 102: frame load interrupted by a policy change.
        // 204: the load was handed to the media player.
        if nsError.domain == "WebKitErrorDomain", [102, 204].contains(nsError.code) { return }

        urlToRetry = (nsError.userInfo[NSURLErrorFailingURLErrorKey] as? URL) ?? webView.url ?? startURL

        let offlineCodes = [
            NSURLErrorNotConnectedToInternet,
            NSURLErrorNetworkConnectionLost,
            NSURLErrorDataNotAllowed,
            NSURLErrorInternationalRoamingOff,
        ]
        let unreachableCodes = [
            NSURLErrorTimedOut,
            NSURLErrorCannotFindHost,
            NSURLErrorCannotConnectToHost,
            NSURLErrorDNSLookupFailed,
        ]

        if nsError.domain == NSURLErrorDomain, offlineCodes.contains(nsError.code) {
            failure = LoadFailure(
                title: "You're offline",
                message: "CreatorOS needs an internet connection. It will reload on its own when you're back online.",
                isOffline: true
            )
        } else if nsError.domain == NSURLErrorDomain, unreachableCodes.contains(nsError.code) {
            failure = LoadFailure(
                title: "Can't reach CreatorOS",
                message: "Check your connection and try again.",
                isOffline: false
            )
        } else {
            failure = LoadFailure(
                title: "Something went wrong",
                message: nsError.localizedDescription,
                isOffline: false
            )
        }
    }
}

// MARK: - WKNavigationDelegate

extension WebShell: WKNavigationDelegate {

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping @MainActor @Sendable (WKNavigationActionPolicy) -> Void
    ) {
        guard let url = navigationAction.request.url else {
            decisionHandler(.cancel)
            return
        }

        // Embedded frames (video players, captchas) are the page's business.
        if let frame = navigationAction.targetFrame, !frame.isMainFrame {
            decisionHandler(.allow)
            return
        }

        switch destination(for: url) {
        case .inApp:
            if navigationAction.targetFrame == nil {
                // A target="_blank" link to the site itself: there are no
                // tabs in the app, so open it right here.
                decisionHandler(.cancel)
                webView.load(navigationAction.request)
            } else {
                decisionHandler(.allow)
            }
        case .safariSheet:
            decisionHandler(.cancel)
            presentSafari(url)
        case .otherApp:
            decisionHandler(.cancel)
            handOff(url, userTapped: navigationAction.navigationType == .linkActivated)
        case .googleSignIn:
            decisionHandler(.cancel)
            showGoogleSignInNotice()
        }
    }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        hasCommittedFirstPage = true
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        failure = nil
        urlToRetry = nil
        hasLoadedFirstPage = true
        webView.scrollView.refreshControl?.endRefreshing()
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        handle(error)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        handle(error)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        // iOS can stop the web process to free memory while the app is in
        // the background, which leaves a blank page. Reload instead.
        if webView.url == nil {
            load(startURL)
        } else {
            webView.reload()
        }
    }
}

// MARK: - WKUIDelegate

extension WebShell: WKUIDelegate {

    /// window.open(...) and target="_blank". WKWebView has no tabs, so the
    /// shell routes the URL itself and never creates a second web view.
    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        if let url = navigationAction.request.url {
            openFromNewWindowRequest(url)
        }
        return nil
    }

    /// window.alert(): without this, WKWebView silently ignores it.
    func webView(
        _ webView: WKWebView,
        runJavaScriptAlertPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping @MainActor @Sendable () -> Void
    ) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler() })
        if !present(alert) {
            completionHandler()
        }
    }

    /// window.confirm(): without this, WKWebView always answers "cancel".
    func webView(
        _ webView: WKWebView,
        runJavaScriptConfirmPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping @MainActor @Sendable (Bool) -> Void
    ) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in completionHandler(false) })
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler(true) })
        if !present(alert) {
            completionHandler(false)
        }
    }
}
