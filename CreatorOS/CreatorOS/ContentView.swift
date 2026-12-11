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
    @State private var launchPhase: LaunchPhase = .showing
    @State private var appLock = AppLock()
    @AppStorage(FeatureFlags.nativeIdeaLabKey) private var usesNativeIdeaLab = false
    @AppStorage(FeatureFlags.nativeScriptStudioKey) private var usesNativeScriptStudio = false
    @AppStorage(FeatureFlags.nativeHomeKey) private var usesNativeHome = false
    @AppStorage(FeatureFlags.nativeCoachKey) private var usesNativeCoach = false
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
            case .active: appLock.sceneDidBecomeActive()
            default: break
            }
        }
        .sheet(isPresented: $isShowingSettings) {
            SettingsView()
        }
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
        // Native screens are beta, each behind Settings > Labs until the API is live.
        if tab == .home && usesNativeHome {
            HomeView()
        } else if tab == .home {
            WebPageView(shell: homeShell, showsProgress: launchPhase == .gone)
        } else if tab == .ideas && usesNativeIdeaLab {
            IdeaLabView()
        } else if tab == .scripts && usesNativeScriptStudio {
            ScriptStudioView()
        } else if tab == .coach && usesNativeCoach {
            CoachView()
        } else {
            // Each other tab creates its shell the first time it's shown.
            OwnedWebPageView(url: tab.url)
        }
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
