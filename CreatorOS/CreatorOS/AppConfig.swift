//
//  AppConfig.swift
//  CreatorOS
//
//  Everything the iOS shell needs to know about the web app, in one place.
//
//  How this test app works: CreatorOS runs on a server (Next.js server
//  actions, API routes, Better Auth sessions, Postgres), so its code can't
//  run on the phone by itself. Instead the app shows the live site,
//  creatoros.onl, inside a native shell. Anything deployed to the site shows
//  up in the app on the next launch or pull-to-refresh, with no rebuild.
//

import Foundation
import SwiftUI
import UIKit

enum AppConfig {
    /// Where the app opens. Signed-out users are redirected to /login by the
    /// site itself (src/proxy.ts), so this works for both states.
    static let startURL = URL(string: "https://www.creatoros.onl/dashboard")!

    /// The live site's origin. Tab and sheet routes are paths under it.
    static let siteURL = URL(string: "https://www.creatoros.onl")!

    /// Profile, YouTube connection and account deletion, shown in a sheet.
    static let settingsURL = siteURL.appending(path: "settings")

    /// Hosts that load inside the app. Any other web link opens in a Safari
    /// sheet on top of the app.
    static let appHosts: Set<String> = ["creatoros.onl", "www.creatoros.onl"]

    /// Sign-in providers whose pages work inside an embedded web view. Their
    /// pages stay in the app so the sign-in round trip (and the session
    /// cookie it sets) lands in the app, not in Safari.
    static let inAppAuthHosts: Set<String> = [
        "discord.com", "www.discord.com", "discordapp.com", "www.discordapp.com",
    ]

    /// Google refuses to show its sign-in page inside embedded web views
    /// ("Error 403: disallowed_useragent"), so navigations here get a native
    /// explanation instead of Google's error page.
    static let googleAuthHosts: Set<String> = ["accounts.google.com"]

    /// Non-web links the app may hand to another app even when a script,
    /// not a tap, triggered them. Any other scheme (for example discord://,
    /// which a sign-in page might try on its own) only opens after a tap, so
    /// a page can't bounce you out of the app mid-flow.
    static let handOffSchemes: Set<String> = [
        "mailto", "tel", "sms", "facetime", "facetime-audio", "maps", "itms-apps", "itms-appss",
    ]

    /// Added to the browser user agent so the site and PostHog can tell app
    /// sessions apart from Safari ones. "Mobile/15E148" is what WKWebView
    /// sends by default; keeping it means nothing that checks for it breaks.
    static var userAgentSuffix: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        return "Mobile/15E148 CreatorOSiOS/\(version)"
    }

    static func isAppHost(_ host: String) -> Bool {
        appHosts.contains(host) || host.hasSuffix(".creatoros.onl")
    }
}

/// Brand colors, copied from the web app's globals.css so native screens
/// (launch, offline) match the site exactly.
enum Brand {
    /// --color-background #0e1116
    static let background = Color(red: 14 / 255, green: 17 / 255, blue: 22 / 255)
    /// --color-accent #f5a623
    static let accent = Color(red: 245 / 255, green: 166 / 255, blue: 35 / 255)
    /// Primary text #e8eaed
    static let text = Color(red: 232 / 255, green: 234 / 255, blue: 237 / 255)
    /// Muted text #8b93a1
    static let textMuted = Color(red: 139 / 255, green: 147 / 255, blue: 161 / 255)

    static let backgroundUIColor = UIColor(red: 14 / 255, green: 17 / 255, blue: 22 / 255, alpha: 1)
    static let accentUIColor = UIColor(red: 245 / 255, green: 166 / 255, blue: 35 / 255, alpha: 1)
}
