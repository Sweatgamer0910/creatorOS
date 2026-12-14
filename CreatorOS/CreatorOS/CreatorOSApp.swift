//
//  CreatorOSApp.swift
//  CreatorOS
//
//  Created by Ayaan Kumar on 12/1/26.
//
//  The native CreatorOS app: SwiftUI tabs on a local store that syncs with
//  creatoros.onl's API. The website only fills in what isn't native yet.
//

import AppIntents
import SwiftUI

@main
struct CreatorOSApp: App {
    /// Picks the data client: live with a saved token, sample data without.
    /// Held as state so the scene re-renders when the client changes.
    @State private var session = AuthSession.shared

    init() {
        PerformanceMarks.launchBegan()
        // Hang and crash reports from MetricKit, kept on this iPhone. Off
        // the main thread: it may read and write files.
        Task.detached(priority: .utility) { DiagnosticsLog.shared.install() }
        // Receive reminder taps, including one that launches the app.
        // This never asks for notification permission.
        Reminders.shared.install()
        // Sends edits saved offline as soon as the network returns.
        SyncScheduler.shared.start()
        // App Intents (Siri, Spotlight, Shortcuts) can launch the app with no
        // UI, so they get the session here rather than from the environment,
        // and read its current API when they run.
        let session = AuthSession.shared
        AppDependencyManager.shared.add(dependency: session)
        #if PERF_SEED
        PerfSeed.startAutoScrollIfRequested()
        #endif
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(\.creatorAPI, session.api)
                // Screens reload when it changes and mark unsynced items.
                .environment(\.localStore, session.store)
                // Reads through the same API, so it follows sign-in and out.
                .environment(\.teamEngine, TeamEngines.make(api: session.api))
                // CreatorOS is dark-only, so the status bar, alerts, and
                // Safari sheets follow suit.
                .preferredColorScheme(.dark)
                .tint(Theme.Palette.accent)
        }
    }
}
