//
//  ShellViews.swift
//  CreatorOS
//
//  The few native screens the app draws itself. Colors and type match the
//  web app so the hand-off between native and web is invisible.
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
            Brand.background

            // Same image and size as the launch screen (Info.plist >
            // UILaunchScreen), centered on the full screen like it is there.
            Image("LaunchLogo")
                .scaleEffect(isLeaving && !reduceMotion ? 1.12 : 1)
                .accessibilityLabel("CreatorOS")

            // Only appears if loading takes a moment, so fast launches stay clean.
            ProgressView()
                .tint(Brand.textMuted)
                .offset(y: 84)
                .opacity(showsSpinner && !isLeaving ? 1 : 0)
                .accessibilityHidden(!showsSpinner)
        }
        .ignoresSafeArea()
        .opacity(isLeaving ? 0 : 1)
        .task {
            try? await Task.sleep(for: .seconds(1.5))
            withAnimation(.easeIn(duration: 0.3)) {
                showsSpinner = true
            }
        }
    }
}

/// Full-screen state for when the site can't be loaded.
struct ConnectionErrorView: View {
    let failure: WebShell.LoadFailure
    let onRetry: @MainActor () -> Void

    var body: some View {
        ZStack {
            Brand.background
                .ignoresSafeArea()

            VStack(spacing: 14) {
                Image(systemName: failure.isOffline ? "wifi.slash" : "exclamationmark.triangle")
                    .font(.system(size: 38, weight: .regular))
                    .foregroundStyle(Brand.textMuted)
                    .padding(.bottom, 6)
                    .accessibilityHidden(true)

                Text(failure.title)
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(Brand.text)
                    .multilineTextAlignment(.center)

                Text(failure.message)
                    .font(.body)
                    .foregroundStyle(Brand.textMuted)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 320)

                Button(action: onRetry) {
                    Text("Try Again")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Brand.background)
                        .padding(.horizontal, 28)
                        .frame(minHeight: 48)
                        .background(Brand.accent, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .padding(.top, 10)
            }
            .padding(24)
        }
    }
}

/// A thin accent-colored bar under the status bar while a full page load is
/// in progress (first launch, reloads). Moving between pages inside the app
/// doesn't trigger it, since the site handles those itself.
struct LoadProgressBar: View {
    let progress: Double
    let isVisible: Bool

    @State private var shownProgress: Double = 0

    var body: some View {
        GeometryReader { proxy in
            Capsule()
                .fill(Brand.accent)
                .frame(width: proxy.size.width * min(max(shownProgress, 0), 1))
        }
        .frame(height: 2.5)
        .opacity(isVisible ? 1 : 0)
        .animation(.easeInOut(duration: isVisible ? 0.15 : 0.45), value: isVisible)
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
                withAnimation(.easeOut(duration: 0.25)) {
                    shownProgress = newValue
                }
            }
        }
    }
}
