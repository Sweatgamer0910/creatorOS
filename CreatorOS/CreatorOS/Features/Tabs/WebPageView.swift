//
//  WebPageView.swift
//  CreatorOS
//
//  One route of the live site with its native chrome: the load progress
//  bar, the offline screen and the shell's alerts. The fallback for what
//  isn't native yet (Settings > Account).
//

import SwiftUI

struct WebPageView: View {
    @ObservedObject var shell: WebShell

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .top) {
            Theme.Palette.background
                .ignoresSafeArea()

            CreatorWebView(shell: shell)

            LoadProgressBar(
                progress: shell.progress,
                isVisible: shell.isLoading
            )

            if let failure = shell.failure {
                ConnectionErrorView(failure: failure) {
                    shell.retry()
                }
                .transition(.opacity)
            }
        }
        .animation(Theme.Motion.standard(reduceMotion: reduceMotion), value: shell.failure)
        .onAppear {
            shell.loadIfNeeded()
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
}

/// A `WebPageView` that owns its shell. The shell (and its web view) is
/// created once, when this view first enters the hierarchy, and lives as
/// long as the view does.
struct OwnedWebPageView: View {
    @StateObject private var shell: WebShell

    init(url: URL) {
        _shell = StateObject(wrappedValue: WebShell(startURL: url))
    }

    var body: some View {
        WebPageView(shell: shell)
    }
}

#Preview {
    OwnedWebPageView(url: AppConfig.settingsURL)
        .preferredColorScheme(.dark)
}
