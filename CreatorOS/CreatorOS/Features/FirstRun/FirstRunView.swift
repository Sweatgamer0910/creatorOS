//
//  FirstRunView.swift
//  CreatorOS
//
//  The first-run flow: four short screens with Skip on every one. Pages
//  slide in the direction you're going and settle with Theme's premiumOut;
//  under Reduce Motion they cross-fade instead. Nothing here asks for a
//  permission.
//

import SwiftUI

struct FirstRunView: View {
    /// Called once, when the flow is finished or skipped.
    let onFinish: () -> Void

    @State private var step: FirstRun.Step
    @State private var isGoingForward = true
    @State private var isShowingSignIn = false
    @State private var isShowingInterview = false
    @AppStorage(FirstRun.interviewOfferedKey) private var hasOfferedInterview = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let session = AuthSession.shared

    /// `startingAt` is for previews; the app always starts at the welcome.
    init(startingAt step: FirstRun.Step = .welcome, onFinish: @escaping () -> Void) {
        _step = State(initialValue: step)
        self.onFinish = onFinish
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ZStack {
                    page
                        .id(step)
                        .transition(transition)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()

                StepDots(step: step)
                    .padding(.bottom, Theme.Space.base)
            }
            .background(Theme.Palette.background)
            .toolbar {
                if let previous = step.previous {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Back") { go(to: previous) }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Skip", action: finish)
                        .foregroundStyle(Theme.Palette.textMuted)
                        .accessibilityHint("Closes the introduction. Everything here is also in Settings.")
                }
            }
        }
        .sensoryFeedback(.selection, trigger: step)
        // Plain sign-in here: the interview is offered on its own page.
        .sheet(isPresented: $isShowingSignIn) {
            SignInView()
        }
        .onChange(of: session.isSignedIn) { _, isSignedIn in
            // Signed in from the account page: on to YouTube.
            if isSignedIn, step == .account { advance() }
        }
        .fullScreenCover(isPresented: $isShowingInterview) {
            MemoryInterviewView(api: session.api, skipsIntro: true) { _ in finish() }
        }
    }

    @ViewBuilder
    private var page: some View {
        switch step {
        case .welcome:
            WelcomePage(onContinue: advance)
        case .account:
            AccountPage(
                isSignedIn: session.isSignedIn,
                onSignIn: { isShowingSignIn = true },
                onContinue: advance
            )
        case .channel:
            ChannelPage(isSignedIn: session.isSignedIn, onContinue: advance)
        case .memory:
            MemoryPage(
                onStart: {
                    hasOfferedInterview = true
                    isShowingInterview = true
                },
                onLater: finish
            )
            .onAppear { hasOfferedInterview = true }
        }
    }

    /// Slides with the direction of travel; a cross-fade under Reduce Motion.
    private var transition: AnyTransition {
        guard !reduceMotion else { return .opacity }
        let leading = AnyTransition.move(edge: .leading).combined(with: .opacity)
        let trailing = AnyTransition.move(edge: .trailing).combined(with: .opacity)
        return isGoingForward
            ? .asymmetric(insertion: trailing, removal: leading)
            : .asymmetric(insertion: leading, removal: trailing)
    }

    private func advance() {
        guard let next = step.next else { return finish() }
        go(to: next)
    }

    private func go(to target: FirstRun.Step) {
        isGoingForward = target.rawValue > step.rawValue
        withAnimation(Theme.Motion.standard(reduceMotion: reduceMotion)) {
            step = target
        }
    }

    private func finish() {
        isShowingInterview = false
        onFinish()
    }
}

// MARK: - Pages

/// Shared page layout: a symbol, a title, a line under it, the page's own
/// content, then its actions pinned to the bottom.
private struct FirstRunPage<Content: View, Actions: View>: View {
    let systemImage: String
    let eyebrow: String
    let title: String
    let message: String
    @ViewBuilder let content: Content
    @ViewBuilder let actions: Actions

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.lg) {
                    Image(systemName: systemImage)
                        .font(Theme.Font.display)
                        .foregroundStyle(Theme.Palette.accent)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: Theme.Space.sm) {
                        Eyebrow(text: eyebrow)
                        Text(title)
                            .font(Theme.Font.h1)
                            .foregroundStyle(Theme.Palette.text)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)
                        Text(message)
                            .font(Theme.Font.bodyLarge)
                            .foregroundStyle(Theme.Palette.textMuted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    content
                }
                .padding(Theme.Space.lg)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            VStack(spacing: Theme.Space.md) {
                actions
            }
            .padding(.horizontal, Theme.Space.lg)
            .padding(.vertical, Theme.Space.base)
        }
    }
}

private struct WelcomePage: View {
    let onContinue: () -> Void

    var body: some View {
        FirstRunPage(
            systemImage: "sparkles.rectangle.stack",
            eyebrow: "Welcome to CreatorOS",
            title: "Your next video, always obvious",
            message: "Planning, scripting, filming and publishing in one calm place."
        ) {
            VStack(alignment: .leading, spacing: Theme.Space.base) {
                FeatureRow(systemImage: "lightbulb", title: "Plan", detail: "Capture ideas, group them into series, and move each video from idea to published.")
                FeatureRow(systemImage: "doc.text", title: "Write and film", detail: "Script in sections, read from the teleprompter, film takes and check them against the script.")
                FeatureRow(systemImage: "person.3", title: "Work with your team", detail: "Six AI teammates, named by role, suggest drafts and notes. Nothing changes until you accept it.")
            }
            .cardSurface()
            Label("CreatorOS asks for the camera, microphone or notifications only when you first use something that needs them.", systemImage: "hand.raised")
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.textMuted)
                .fixedSize(horizontal: false, vertical: true)
        } actions: {
            Button(action: onContinue) {
                    Text("Continue").frame(maxWidth: .infinity)
                }
                .buttonStyle(.creatorPrimary)
        }
    }
}

private struct AccountPage: View {
    let isSignedIn: Bool
    let onSignIn: () -> Void
    let onContinue: () -> Void

    var body: some View {
        FirstRunPage(
            systemImage: "person.crop.circle",
            eyebrow: "Your account",
            title: isSignedIn ? "You're signed in" : "Sign in, or start right away",
            message: isSignedIn
                ? "Your work syncs with creatoros.onl, and keeps working offline."
                : "With an account, your work syncs with creatoros.onl. Without one, everything you make stays on this iPhone, and you can upload it if you sign in later."
        ) {
            EmptyView()
        } actions: {
            if isSignedIn {
                Button(action: onContinue) {
                        Text("Continue").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.creatorPrimary)
            } else {
                Button(action: onSignIn) {
                        Text("Sign In").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.creatorPrimary)
                Button(action: onContinue) {
                        Text("Continue Without an Account").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.creatorSecondary)
            }
        }
    }
}

private struct ChannelPage: View {
    let isSignedIn: Bool
    let onContinue: () -> Void

    @Environment(\.openURL) private var openURL

    var body: some View {
        FirstRunPage(
            systemImage: "play.rectangle",
            eyebrow: "Optional",
            title: "Connect your YouTube channel",
            message: "Your health score, channel stats and the Analyst's read of each video come from YouTube. Everything else works without it."
        ) {
            Text(isSignedIn
                ? "YouTube's sign-in only works in Safari, so connecting opens creatoros.onl there. Come back here when you're done."
                : "Connecting a channel needs a CreatorOS account. You can sign in and connect any time from Settings.")
                .font(Theme.Font.body)
                .foregroundStyle(Theme.Palette.textMuted)
                .fixedSize(horizontal: false, vertical: true)
                .cardSurface()
        } actions: {
            if isSignedIn {
                Button {
                    openURL(AppConfig.settingsURL)
                } label: {
                    Label("Connect on creatoros.onl", systemImage: "safari")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.creatorPrimary)
                .accessibilityHint("Opens your CreatorOS settings in Safari")
                Button(action: onContinue) {
                        Text("Not Now").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.creatorSecondary)
            } else {
                Button(action: onContinue) {
                        Text("Continue").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.creatorPrimary)
            }
        }
    }
}

private struct MemoryPage: View {
    let onStart: () -> Void
    let onLater: () -> Void

    var body: some View {
        FirstRunPage(
            systemImage: "brain",
            eyebrow: "Channel Memory",
            title: "Teach your team your voice",
            message: "Five short questions, about 3 minutes. Every teammate reads your answers before writing, so drafts sound like you."
        ) {
            Label("Saved exactly as you write them. See, change or delete any answer in Settings › Channel Memory.", systemImage: "eye")
                .font(Theme.Font.body)
                .foregroundStyle(Theme.Palette.text)
                .fixedSize(horizontal: false, vertical: true)
                .cardSurface()
        } actions: {
            Button(action: onStart) {
                    Text("Start the Interview").frame(maxWidth: .infinity)
                }
                .buttonStyle(.creatorPrimary)
            Button(action: onLater) {
                    Text("Maybe Later").frame(maxWidth: .infinity)
                }
                .buttonStyle(.creatorSecondary)
        }
    }
}

// MARK: - Pieces

private struct FeatureRow: View {
    let systemImage: String
    let title: String
    let detail: String
    /// Grows with text size so the column stays one width per size.
    @ScaledMetric(relativeTo: .body) private var symbolColumn = Theme.Onboarding.symbolColumn

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Space.md) {
            Image(systemName: systemImage)
                .foregroundStyle(Theme.Palette.accent)
                .frame(width: symbolColumn)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                Text(title)
                    .font(Theme.Font.h3)
                    .foregroundStyle(Theme.Palette.text)
                Text(detail)
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Where you are in the flow. The current step stretches into a pill.
private struct StepDots: View {
    let step: FirstRun.Step
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: Theme.Space.sm) {
            ForEach(FirstRun.Step.allCases) { dot in
                Capsule()
                    .fill(dot == step ? Theme.Palette.accent : Theme.Palette.border)
                    .frame(
                        width: dot == step ? Theme.Onboarding.activeDotWidth : Theme.Onboarding.dot,
                        height: Theme.Onboarding.dot
                    )
            }
        }
        .animation(reduceMotion ? nil : Theme.Motion.snappy, value: step)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(step.position)
    }
}

#Preview("First run") {
    FirstRunView(onFinish: {})
        .preferredColorScheme(.dark)
}

#Preview("Account") {
    FirstRunView(startingAt: .account, onFinish: {})
        .preferredColorScheme(.dark)
}

#Preview("YouTube") {
    FirstRunView(startingAt: .channel, onFinish: {})
        .preferredColorScheme(.dark)
}

#Preview("Channel Memory") {
    FirstRunView(startingAt: .memory, onFinish: {})
        .preferredColorScheme(.dark)
}
