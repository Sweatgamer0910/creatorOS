//
//  ContentView.swift
//  CreatorOS
//
//  The app's root: a native tab bar (Home, Ideas, Scripts, Pipeline,
//  Coach), each tab showing its route of the live site in its own web
//  view for now, with the launch overlay on top until Home is ready.
//

import SwiftUI

struct ContentView: View {
    /// Home's shell lives here, not in its tab, because the launch overlay
    /// waits on it.
    @StateObject private var homeShell = WebShell(startURL: AppTab.home.url)
    @State private var selectedTab: AppTab = .home
    @State private var isShowingSettings = false
    @State private var isShowingSignIn = false
    @State private var launchPhase: LaunchPhase = .showing
    @State private var appLock = AppLock()
    private let reminders = Reminders.shared
    private let session = AuthSession.shared
    @AppStorage(FeatureFlags.nativeIdeaLabKey) private var usesNativeIdeaLab = false
    @AppStorage(FeatureFlags.nativeScriptStudioKey) private var usesNativeScriptStudio = false
    @AppStorage(FeatureFlags.nativeHomeKey) private var usesNativeHome = false
    @AppStorage(FeatureFlags.nativeCoachKey) private var usesNativeCoach = false
    @AppStorage(FeatureFlags.nativePipelineKey) private var usesNativePipeline = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    enum LaunchPhase {
        case showing, leaving, gone
    }

    var body: some View {
        ZStack {
            TabView(selection: $selectedTab) {
                ForEach(AppTab.allCases) { tab in
                    TabScreen(tab: tab, onShowProfile: { isShowingSettings = true }) {
                        page(for: tab)
                    }
                    .tabItem { Label(tab.title, systemImage: tab.systemImage) }
                    .tag(tab)
                }
            }
            .sensoryFeedback(.selection, trigger: selectedTab)

            if launchPhase != .gone {
                LaunchOverlay(isLeaving: launchPhase == .leaving, reduceMotion: reduceMotion)
                    .allowsHitTesting(launchPhase == .showing)
            }
        }
        // The lock screen lives in its own window above everything
        // (see LockShield.swift); hide what's under it from VoiceOver.
        .accessibilityHidden(appLock.isShieldVisible)
        .background(LockShieldInstaller(lock: appLock))
        .onChange(of: scenePhase, initial: true) { _, phase in
            switch phase {
            case .background: appLock.sceneDidEnterBackground()
            case .active:
                appLock.sceneDidBecomeActive()
                syncBackgroundWork()
            default: break
            }
        }
        .onChange(of: session.isSignedIn) {
            // The data source just changed (sign-in, sign-out or an expired
            // token): bring reminders, queued ideas and the widget in line.
            syncBackgroundWork()
        }
        .confirmationDialog(
            "Upload what you made on this iPhone?",
            isPresented: uploadOfferBinding,
            titleVisibility: .visible,
            presenting: session.uploadOffer
        ) { _ in
            Button("Upload to My Account") { session.acceptUpload() }
            Button("Keep on This iPhone", role: .cancel) { session.declineUpload() }
        } message: { offer in
            Text("You made \(offer.description) while signed out. Upload them to your CreatorOS account? Sample data stays behind.")
        }
        .alert("You've been signed out", isPresented: sessionExpiredBinding) {
            Button("Sign In") {
                isShowingSettings = false
                isShowingSignIn = true
            }
            Button("Not Now", role: .cancel) {}
        } message: {
            Text("Your CreatorOS session ended. Changes that haven't synced are kept on this iPhone and upload when you sign in again.")
        }
        .onChange(of: reminders.requestedTab, initial: true) { _, tab in
            // A reminder was tapped: go straight to its tab.
            guard let tab else { return }
            isShowingSettings = false
            if tab == .home && !usesNativeHome {
                // Rooms open from native Home; the web dashboard can't, so
                // the reminder lands on the video in Pipeline instead.
                reminders.requestedRoom = nil
                selectedTab = .pipeline
            } else {
                selectedTab = tab
            }
            reminders.requestedTab = nil
        }
        .sheet(isPresented: $isShowingSettings) {
            SettingsView()
        }
        .signInSheet(isPresented: $isShowingSignIn)
        .onChange(of: homeShell.hasCommittedFirstPage) { _, hasCommitted in
            // The page is arriving. Give it a moment to paint (its CSS blocks
            // rendering, and the web view shows the brand background until
            // then), rather than waiting for every last script and image.
            guard hasCommitted else { return }
            Task {
                try? await Task.sleep(for: .seconds(1.2))
                finishLaunch()
            }
        }
        .onChange(of: homeShell.hasLoadedFirstPage) { _, hasLoaded in
            if hasLoaded {
                finishLaunch()
            }
        }
        .onChange(of: homeShell.failure) { _, failure in
            if failure != nil {
                finishLaunch()
            }
        }
        .task {
            if usesNativeHome {
                // Native Home draws itself; there's no web page to wait for,
                // and no reason to load /dashboard in the background.
                finishLaunch()
                return
            }
            homeShell.loadIfNeeded()
            // Never hold the launch screen longer than this, even on a slow
            // connection. The page keeps loading behind it either way.
            try? await Task.sleep(for: .seconds(10))
            finishLaunch()
        }
    }

    @ViewBuilder
    private func page(for tab: AppTab) -> some View {
        // Native screens are beta, each behind Settings > Labs. Each one
        // keeps the API it was created with, so `.id` rebuilds it (with a
        // fresh model) when the session switches between the account and this iPhone.
        if tab == .home && usesNativeHome {
            HomeView().id(session.isSignedIn)
        } else if tab == .home {
            WebPageView(shell: homeShell, showsProgress: launchPhase == .gone)
        } else if tab == .ideas && usesNativeIdeaLab {
            IdeaLabView().id(session.isSignedIn)
        } else if tab == .scripts && usesNativeScriptStudio {
            ScriptStudioView().id(session.isSignedIn)
        } else if tab == .pipeline && usesNativePipeline {
            PipelineView().id(session.isSignedIn)
        } else if tab == .coach && usesNativeCoach {
            CoachView().id(session.isSignedIn)
        } else {
            // Each other tab creates its shell the first time it's shown.
            OwnedWebPageView(url: tab.url)
        }
    }

    /// Keeps reminders in step with due dates that changed, brings in ideas
    /// saved from the share sheet, and refreshes the widget's snapshot.
    /// Reminders are a no-op unless they're on and allowed.
    private func syncBackgroundWork() {
        let api = session.api
        // Send edits saved offline and refresh the local copy.
        Task { await session.syncNow() }
        Task { await reminders.reschedule(using: api) }
        Task { await IdeaImporter.shared.importPending(using: api) }
        Task { await WidgetSync.refresh(using: api) }
    }

    private var uploadOfferBinding: Binding<Bool> {
        Binding(
            get: { session.uploadOffer != nil },
            set: { if !$0 { session.declineUpload() } }
        )
    }

    private var sessionExpiredBinding: Binding<Bool> {
        Binding(
            get: { session.sessionExpired },
            set: { session.sessionExpired = $0 }
        )
    }

    private func finishLaunch() {
        guard launchPhase == .showing else { return }
        let duration = reduceMotion ? Theme.Motion.base : Theme.Motion.settle
        withAnimation(.easeOut(duration: duration)) {
            launchPhase = .leaving
        }
        Task {
            try? await Task.sleep(for: .seconds(duration))
            launchPhase = .gone
        }
    }
}

#Preview {
    ContentView()
        .preferredColorScheme(.dark)
}
