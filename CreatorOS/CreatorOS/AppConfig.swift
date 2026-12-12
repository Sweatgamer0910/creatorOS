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
    nonisolated static let siteURL = URL(string: "https://www.creatoros.onl")!

    /// Web flows the native sign-in screen links to (they send emails).
    static let signUpURL = siteURL.appending(path: "signup")
    static let forgotPasswordURL = siteURL.appending(path: "forgot-password")

    /// The versioned JSON API native screens use (see LiveCreatorAPI.swift).
    nonisolated static let apiBaseURL = siteURL.appending(path: "api/v1")

    /// Identifies native API calls in server logs.
    nonisolated static var apiUserAgent: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        return "CreatorOSiOS/\(version)"
    }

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

/// Switches for native screens that are still in beta. Each one defaults to
/// off, so the web version stays what people see until the native one is
/// backed by the real API. Stored in UserDefaults (bind with @AppStorage).
nonisolated enum FeatureFlags {
    /// Ideas tab shows the native Idea Lab instead of /ideas.
    static let nativeIdeaLabKey = "nativeIdeaLabEnabled"
    /// Scripts tab shows the native Script Studio instead of /scripts.
    static let nativeScriptStudioKey = "nativeScriptStudioEnabled"
    /// Home tab shows the native Home instead of /dashboard.
    static let nativeHomeKey = "nativeHomeEnabled"
    /// Pipeline tab shows the native board instead of /pipeline.
    static let nativePipelineKey = "nativePipelineEnabled"
    /// Coach tab shows the native Analyst instead of /coach.
    static let nativeCoachKey = "nativeCoachEnabled"

    /// Build switch for Private Cloud Compute (iOS 27+): the Writer and
    /// Researcher draft on Apple's servers for longer drafts, falling back
    /// to the on-device model. OFF. Turning it on needs the paid Apple
    /// Developer Program ($99/yr), the App Store Small Business Program and
    /// the managed `com.apple.developer.private-cloud-compute` entitlement.
    /// Ask Ayaan before changing this. While false, the Labs toggle below is
    /// hidden and nothing ever reaches Private Cloud Compute.
    static let privateCloudComputeBuildEnabled = false
    /// The user's Labs toggle, read only when the build switch is on.
    static let privateCloudComputeKey = "privateCloudComputeEnabled"
}
