//
//  LockScreenView.swift
//  CreatorOS
//
//  The branded shield shown over the app when App Lock is on. The logo
//  sits exactly where the iOS launch screen puts it, so a locked cold
//  launch goes from launch screen to lock screen without a jump.
//
//  When the app is only covered (in the background, not yet locked), the
//  same view shows without the unlock controls.
//

import SwiftUI

struct LockScreenView: View {
    /// False for the plain background cover: logo only.
    let showsUnlock: Bool
    let methodName: String
    let methodSystemImage: String
    let isAuthenticating: Bool
    let failureMessage: String?
    let onUnlock: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        ZStack {
            Theme.Palette.background
                .ignoresSafeArea()

            if showsUnlock && dynamicTypeSize.isAccessibilitySize {
                stackedLayout
            } else {
                logo
                    .ignoresSafeArea()
                if showsUnlock {
                    bottomControls
                }
            }
        }
        .accessibilityAddTraits(.isModal)
    }

    private var logo: some View {
        Image("LaunchLogo")
            .accessibilityLabel("CreatorOS")
    }

    /// Standard text sizes: logo centered like the launch screen, controls
    /// pinned to the bottom.
    private var bottomControls: some View {
        VStack(spacing: Theme.Space.base) {
            Spacer()
            message
            unlockButton
                .padding(.top, Theme.Space.sm)
        }
        .padding(.horizontal, Theme.Space.lg)
        .padding(.bottom, Theme.Space.xl)
    }

    /// Accessibility text sizes: the text is too big to share the screen with
    /// a centered logo, so everything stacks and scrolls if it has to.
    private var stackedLayout: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: Theme.Space.lg) {
                    logo
                    message
                    unlockButton
                }
                .padding(Theme.Space.lg)
                .frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    private var message: some View {
        VStack(spacing: Theme.Space.sm) {
            Text("CreatorOS is locked")
                .font(Theme.Font.h2)
                .foregroundStyle(Theme.Palette.text)
                .accessibilityAddTraits(.isHeader)

            Text(failureMessage ?? "Use \(methodName) to open your workspace.")
                .font(Theme.Font.body)
                .foregroundStyle(failureMessage == nil ? Theme.Palette.textMuted : Theme.Palette.danger)
        }
        .multilineTextAlignment(.center)
    }

    private var unlockButton: some View {
        Button {
            onUnlock()
        } label: {
            Label("Unlock CreatorOS", systemImage: methodSystemImage)
                // At accessibility sizes the icon squeezes the title into
                // a hyphenated wrap; the words alone read better.
                .labelStyle(AdaptiveLabelStyle())
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.creatorPrimary)
        .disabled(isAuthenticating)
    }
}

/// Icon and title normally; title only at accessibility text sizes.
private struct AdaptiveLabelStyle: LabelStyle {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    func makeBody(configuration: Configuration) -> some View {
        if dynamicTypeSize.isAccessibilitySize {
            configuration.title
        } else {
            Label(configuration)
        }
    }
}

#Preview("Locked") {
    LockScreenView(
        showsUnlock: true,
        methodName: "Face ID",
        methodSystemImage: "faceid",
        isAuthenticating: false,
        failureMessage: nil,
        onUnlock: {}
    )
    .preferredColorScheme(.dark)
}

#Preview("Background cover") {
    LockScreenView(
        showsUnlock: false,
        methodName: "Face ID",
        methodSystemImage: "faceid",
        isAuthenticating: false,
        failureMessage: nil,
        onUnlock: {}
    )
    .preferredColorScheme(.dark)
}
