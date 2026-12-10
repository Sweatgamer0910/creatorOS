//
//  ContentView.swift
//  CreatorOS
//
//  The whole app is one screen: the live CreatorOS site in a web view,
//  with native pieces layered on top (launch screen, load progress,
//  offline screen, alerts).
//

import SwiftUI

struct ContentView: View {
    @StateObject private var shell = WebShell(startURL: AppConfig.startURL)
    @State private var launchPhase: LaunchPhase = .showing
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    enum LaunchPhase {
        case showing, leaving, gone
    }

    var body: some View {
        ZStack(alignment: .top) {
            // Shows through behind the status bar, above the web page.
            Brand.background
                .ignoresSafeArea()

            CreatorWebView(shell: shell)
                // The site pads its own bottom tab bar for the home indicator,
                // and the web view moves its content for the keyboard itself,
                // so only the top (status bar) safe area applies.
                .ignoresSafeArea(edges: .bottom)

            LoadProgressBar(
                progress: shell.progress,
                isVisible: shell.isLoading && launchPhase == .gone
            )

            if let failure = shell.failure {
                ConnectionErrorView(failure: failure) {
                    shell.retry()
                }
                .transition(.opacity)
            }

            if launchPhase != .gone {
                LaunchOverlay(isLeaving: launchPhase == .leaving, reduceMotion: reduceMotion)
                    .allowsHitTesting(launchPhase == .showing)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: shell.failure)
        .onChange(of: shell.hasCommittedFirstPage) { _, hasCommitted in
            // The page is arriving. Give it a moment to paint (its CSS blocks
            // rendering, and the web view shows the brand background until
            // then), rather than waiting for every last script and image.
            guard hasCommitted else { return }
            Task {
                try? await Task.sleep(for: .seconds(1.2))
                finishLaunch()
            }
        }
        .onChange(of: shell.hasLoadedFirstPage) { _, hasLoaded in
            if hasLoaded {
                finishLaunch()
            }
        }
        .onChange(of: shell.failure) { _, failure in
            if failure != nil {
                finishLaunch()
            }
        }
        .task {
            // Never hold the launch screen longer than this, even on a slow
            // connection. The page keeps loading behind it either way.
            try? await Task.sleep(for: .seconds(10))
            finishLaunch()
        }
        .alert(
            shell.notice?.title ?? "",
            isPresented: $shell.isShowingNotice,
            presenting: shell.notice
        ) { _ in
            Button("OK", role: .cancel) {}
        } message: { notice in
            Text(notice.message)
        }
    }

    private func finishLaunch() {
        guard launchPhase == .showing else { return }
        let duration = reduceMotion ? 0.2 : 0.45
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
}
