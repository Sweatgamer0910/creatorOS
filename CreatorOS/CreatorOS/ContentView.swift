//
//  ContentView.swift
//  CreatorOS
//
//  The app's root: a native tab bar (Home, Ideas, Scripts, Pipeline,
//  Growth), every tab a SwiftUI screen, with the launch overlay fading out
//  on top. The website only appears for what isn't native yet (Settings >
//  Account). The first time, a short first-run flow follows the launch
//  screen (FirstRunView): the next video's idea, an account or not, and
//  YouTube when signed in. Skipping all of it takes two taps.
//

import SwiftUI

struct ContentView: View {
    @State private var selectedTab: AppTab = .home
    @State private var router = TabRouter()
    @State private var isShowingSettings = false
    @State private var isShowingSignIn = false
    @State private var launchPhase: LaunchPhase = .showing
    @State private var appLock = AppLock()
    @State private var isShowingFirstRun = false
    /// The widget's Add Idea (or an empty widget) asked for quick capture.
    @State private var isCapturingIdea = false
    @AppStorage(FirstRun.completedKey) private var hasCompletedFirstRun = false
    private let reminders = Reminders.shared
    private let session = AuthSession.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    enum LaunchPhase {
        case showing, leaving, gone
    }

    var body: some View {
        ZStack {
            TabView(selection: tabSelection) {
                ForEach(AppTab.allCases) { tab in
                    TabScreen(tab: tab, router: router, onShowProfile: { isShowingSettings = true }) {
                        page(for: tab)
                    }
                    .tabItem { Label(tab.title, systemImage: tab.systemImage) }
                    .tag(tab)
                }
            }
            .minimizesTabBarOnScroll()

            if launchPhase != .gone {
                LaunchOverlay(isLeaving: launchPhase == .leaving)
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
        .onChange(of: router.requestedTab) { _, tab in
            // A screen linked to another tab (Home → Growth).
            guard let tab else { return }
            selectedTab = tab
            router.requestedTab = nil
        }
        .onChange(of: reminders.requestedTab, initial: true) { _, tab in
            // A reminder was tapped: go straight to its tab.
            guard let tab else { return }
            isShowingSettings = false
            selectedTab = tab
            reminders.requestedTab = nil
        }
        .sheet(isPresented: $isShowingSettings) {
            SettingsView()
        }
        .onOpenURL { open($0) }
        .sheet(isPresented: $isCapturingIdea) {
            QuickIdeaSheet(
                onSave: { title in
                    do {
                        try await IdeaCapture.save(title: title, using: session.api)
                        Haptics.success()
                        return true
                    } catch {
                        return false
                    }
                },
                footer: "Saved to Idea Lab, with a room for it."
            )
        }
        .signInSheet(isPresented: $isShowingSignIn)
        .fullScreenCover(isPresented: $isShowingFirstRun) {
            FirstRunView {
                // Ends on Home, where the idea typed on page one is the hero.
                selectedTab = .home
                hasCompletedFirstRun = true
                isShowingFirstRun = false
            }
        }
        .task {
            // Home draws itself from the local store, so there's nothing to
            // wait for: hand off from the launch screen straight away.
            finishLaunch()
        }
    }

    /// Each screen keeps the API it was created with, so `.id` rebuilds it
    /// (with a fresh model) when the session switches between the account
    /// and this iPhone.
    @ViewBuilder
    private func page(for tab: AppTab) -> some View {
        switch tab {
        case .home: HomeView().id(session.isSignedIn)
        case .ideas: IdeaLabView().id(session.isSignedIn)
        case .scripts: ScriptStudioView().id(session.isSignedIn)
        case .pipeline: PipelineView().id(session.isSignedIn)
        case .coach: CoachView().id(session.isSignedIn)
        }
    }

    /// Keeps reminders in step with due dates that changed, brings in ideas
    /// saved from the share sheet, and refreshes the widget's snapshot.
    /// Reminders are a no-op unless they're on and allowed.
    private func syncBackgroundWork() {
        let api = session.api
        // Send edits saved offline and refresh the local copy.
        Task { await session.syncNow() }
        // The name, photo and YouTube connection may have changed on the
        // web (connecting YouTube happens in Safari).
        Task { await session.refreshProfile() }
        Task { await reminders.reschedule(using: api) }
        Task { await IdeaImporter.shared.importPending(using: api) }
        Task { await WidgetSync.refresh(using: api) }
    }

    /// A widget was tapped (WidgetLink). A room opens the way a reminder
    /// does: Home shows, then pushes the room.
    private func open(_ url: URL) {
        guard let destination = WidgetLink.destination(from: url) else { return }
        isShowingSettings = false
        switch destination {
        case .room(let id, let title):
            reminders.requestedRoom = .room(id: id, title: title)
            reminders.requestedTab = .home
        case .idea(let id):
            reminders.requestedTab = .home
            Task {
                // An idea without a room yet: the room screen offers one.
                if let idea = try? await session.api.listIdeas().first(where: { $0.id == id }) {
                    reminders.requestedRoom = .idea(idea)
                }
            }
        case .capture:
            isCapturingIdea = true
        case .home:
            selectedTab = .home
        }
    }

    /// Selecting the tab that's already showing pops it to its root, then
    /// scrolls it to the top (TabRouter). Other tabs keep their place.
    private var tabSelection: Binding<AppTab> {
        Binding(
            get: { selectedTab },
            set: { tab in
                if tab == selectedTab { router.reselect(tab) }
                selectedTab = tab
            }
        )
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
            startFirstRunIfNeeded()
        }
    }

    /// Once, after the launch screen has gone. Someone already signed in
    /// has been using the app, so they're marked done instead.
    private func startFirstRunIfNeeded() {
        guard !hasCompletedFirstRun else { return }
        if FirstRun.shouldShow(hasCompleted: hasCompletedFirstRun, isSignedIn: session.isSignedIn) {
            isShowingFirstRun = true
        } else {
            hasCompletedFirstRun = true
        }
    }
}

#Preview {
    ContentView()
        .preferredColorScheme(.dark)
}

private extension View {
    /// The tab bar shrinks while scrolling down on iOS 26 and later.
    @ViewBuilder
    func minimizesTabBarOnScroll() -> some View {
        if #available(iOS 26, *) {
            tabBarMinimizeBehavior(.onScrollDown)
        } else {
            self
        }
    }
}
