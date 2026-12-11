//
//  ShellViews.swift
//  CreatorOS
//
//  The few native screens the app draws around the web pages. Colors and
//  type come from Theme, which mirrors the web app, so the hand-off between
//  native and web is invisible.
//

import SwiftUI

/// Picks up exactly where the iOS launch screen leaves off (same background,
/// same logo, same position), then fades away once the first page is ready.
struct LaunchOverlay: View {
    let isLeaving: Bool
    let reduceMotion: Bool

    @State private var showsSpinner = false

    var body: some View {
        ZStack {
            Theme.Palette.background

            // Same image and size as the launch screen (Info.plist >
            // UILaunchScreen), centered on the full screen like it is there.
            Image("LaunchLogo")
                .scaleEffect(isLeaving && !reduceMotion ? 1.12 : 1)
                .accessibilityLabel("CreatorOS")

            // Only appears if loading takes a moment, so fast launches stay clean.
            ProgressView()
                .tint(Theme.Palette.textMuted)
                .offset(y: Theme.Size.launchSpinnerOffset)
                .opacity(showsSpinner && !isLeaving ? 1 : 0)
                .accessibilityLabel("Loading")
                .accessibilityHidden(!showsSpinner)
        }
        .ignoresSafeArea()
        .opacity(isLeaving ? 0 : 1)
        .task {
            try? await Task.sleep(for: .seconds(1.5))
            withAnimation(.easeIn(duration: Theme.Motion.slow)) {
                showsSpinner = true
            }
        }
    }
}

/// Full-screen state for when the site can't be loaded. Scrolls when the
/// text is too large to fit, and stays centered when it isn't.
struct ConnectionErrorView: View {
    let failure: WebShell.LoadFailure
    let onRetry: @MainActor () -> Void

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                content
                    .frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background(Theme.Palette.background.ignoresSafeArea())
    }

    private var content: some View {
        VStack(spacing: Theme.Space.md) {
            Image(systemName: failure.isOffline ? "wifi.slash" : "exclamationmark.triangle")
                .font(.system(.largeTitle))
                .foregroundStyle(Theme.Palette.textMuted)
                .padding(.bottom, Theme.Space.xs)
                .accessibilityHidden(true)

            Text(failure.title)
                .font(Theme.Font.h2)
                .foregroundStyle(Theme.Palette.text)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)

            Text(failure.message)
                .font(Theme.Font.bodyLarge)
                .foregroundStyle(Theme.Palette.textMuted)
                .multilineTextAlignment(.center)
                .frame(maxWidth: Theme.Size.readableText)

            Button("Try Again", action: onRetry)
                .buttonStyle(.creatorPrimary)
                .padding(.top, Theme.Space.sm)
        }
        .padding(Theme.Space.lg)
    }
}

/// A thin accent-colored bar under the navigation bar while a full page
/// load is in progress (first load, reloads). Moving between pages inside
/// the site doesn't trigger it, since the site handles those itself.
struct LoadProgressBar: View {
    let progress: Double
    let isVisible: Bool

    @State private var shownProgress: Double = 0

    var body: some View {
        GeometryReader { proxy in
            Capsule()
                .fill(Theme.Palette.accent)
                .frame(width: proxy.size.width * min(max(shownProgress, 0), 1))
        }
        .frame(height: Theme.Size.progressBar)
        .opacity(isVisible ? 1 : 0)
        .animation(.easeInOut(duration: isVisible ? Theme.Motion.fast : Theme.Motion.settle), value: isVisible)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onChange(of: progress, initial: true) { oldValue, newValue in
            if newValue < oldValue {
                // A new load started: jump back to the start instead of
                // animating the bar backwards.
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    shownProgress = newValue
                }
            } else {
                withAnimation(.easeOut(duration: Theme.Motion.slow)) {
                    shownProgress = newValue
                }
            }
        }
    }
}

#Preview("Launch overlay") {
    LaunchOverlay(isLeaving: false, reduceMotion: false)
        .preferredColorScheme(.dark)
}

#Preview("Offline") {
    ConnectionErrorView(
        failure: WebShell.LoadFailure(
            title: "You're offline",
            message: "CreatorOS needs an internet connection. It will reload on its own when you're back online.",
            isOffline: true
        ),
        onRetry: {}
    )
    .preferredColorScheme(.dark)
}

#Preview("Progress bar") {
    VStack {
        LoadProgressBar(progress: 0.6, isVisible: true)
        Spacer()
    }
    .background(Theme.Palette.background)
    .preferredColorScheme(.dark)
}
