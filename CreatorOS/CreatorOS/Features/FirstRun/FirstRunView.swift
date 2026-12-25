//
//  FirstRunView.swift
//  CreatorOS
//
//  The first minute, showing the product instead of describing it:
//  1. "What's your next video about?" Continue saves a real idea, and its
//     Stage Track draws itself in.
//  2. Sign in, or keep going without an account, each saying exactly what
//     it means.
//  3. Connect YouTube, only once signed in.
//  Then Home, with that idea as the hero. Skip is on every page, so
//  skipping everything is two taps. Pages slide in the direction you're
//  going and settle with Theme's premiumOut; under Reduce Motion they
//  cross-fade. Nothing here asks for a permission.
//

import SwiftUI

struct FirstRunView: View {
    /// Called once, when the flow is finished or skipped.
    let onFinish: () -> Void

    @State private var step: FirstRun.Step
    @State private var model: FirstRunModel
    @State private var isGoingForward = true
    @State private var isShowingSignIn = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    private let session = AuthSession.shared

    /// `startingAt` and `model` are for previews; the app starts at the idea.
    init(
        startingAt step: FirstRun.Step = .idea,
        model: FirstRunModel? = nil,
        onFinish: @escaping () -> Void
    ) {
        _step = State(initialValue: step)
        _model = State(initialValue: model ?? FirstRunModel())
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

                // At accessibility sizes the page scrolls to the bottom
                // edge and the dots move up into the bar, so they never
                // sit on top of the page's last line.
                if !typeSize.isAccessibilitySize {
                    StepDots(step: step, isSignedIn: session.isSignedIn)
                        .padding(.bottom, Theme.Space.base)
                }
            }
            .background(Theme.Palette.background)
            .toolbar {
                if typeSize.isAccessibilitySize {
                    ToolbarItem(placement: .principal) {
                        StepDots(step: step, isSignedIn: session.isSignedIn)
                    }
                }
                if let previous = step.previous {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Back") { go(to: previous) }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Skip") { skip() }
                        .foregroundStyle(Theme.Palette.textMuted)
                        .disabled(model.isSaving)
                        .accessibilityHint(skipHint)
                }
            }
        }
        .sheet(isPresented: $isShowingSignIn) {
            SignInView()
        }
        .onChange(of: session.isSignedIn) { _, isSignedIn in
            // Signed in from the account page: on to YouTube.
            if isSignedIn, step == .account { advance() }
        }
        .onDisappear {
            session.uploadsWithoutAsking = false
        }
    }

    @ViewBuilder
    private var page: some View {
        switch step {
        case .idea:
            IdeaPage(model: model, onSaved: { advance() })
        case .account:
            AccountChoicePage(
                ideaTitle: model.saved?.title,
                isSignedIn: session.isSignedIn,
                onSignIn: { signIn() },
                onContinue: { advance() }
            )
        case .channel:
            ChannelPage(isConnected: session.profile?.youtubeConnected == true, onContinue: { finish() })
        }
    }

    /// Skip leaves this page: the idea goes on to the account choice; the
    /// account and YouTube pages end the flow, on Home.
    private func skip() {
        if let next = FirstRun.afterSkipping(step) { go(to: next) } else { finish() }
    }

    private var skipHint: String {
        step == .idea
            ? "Goes on without saving an idea"
            : "Closes the introduction and opens Home. Everything here is also in Settings."
    }

    /// The account page says signing in takes what was made here along, so
    /// the session uploads it without asking a second time.
    private func signIn() {
        session.uploadsWithoutAsking = true
        isShowingSignIn = true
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
        guard let next = step.next(isSignedIn: session.isSignedIn) else { return finish() }
        go(to: next)
    }

    private func go(to target: FirstRun.Step) {
        isGoingForward = target.rawValue > step.rawValue
        withAnimation(Theme.Motion.standard(reduceMotion: reduceMotion)) {
            step = target
        }
    }

    private func finish() {
        session.uploadsWithoutAsking = false
        onFinish()
    }
}

// MARK: - Page one: the idea

private struct IdeaPage: View {
    @Bindable var model: FirstRunModel
    let onSaved: () -> Void

    /// Between the save and moving on: the button shows its done state.
    @State private var isSettling = false
    @FocusState private var isFocused: Bool
    @Environment(\.creatorAPI) private var api
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        OnboardingPage(
            title: "What's your next video about?",
            message: model.saved == nil ? "A working title or a rough idea is plenty." : "Saved to Idea Lab."
        ) {
            if let idea = model.saved {
                FirstIdea(title: idea.title, drawsIn: isSettling)
            } else {
                WritingField(placeholder: "A working title or a rough idea", text: $model.title, focus: $isFocused)
                    .submitLabel(.done)
                    .onSubmit { save() }
                    .onChange(of: model.title) { model.titleChanged() }
                    .accessibilityLabel("Your next video")
                if let message = model.errorMessage {
                    InlineError(message: message)
                }
            }
        } actions: {
            Button {
                if model.saved == nil { save() } else { onSaved() }
            } label: {
                ContinueLabel(isSaving: model.isSaving, isSaved: isSettling)
            }
            .buttonStyle(.creatorPrimary)
            .disabled(isSettling || (model.saved == nil && !model.canSave))
            ChoiceCaption(model.saved == nil
                ? "Saved as an idea you can open, write and film from."
                : "It's waiting on Home as your next video.")
        }
        .animation(Theme.Motion.standard(reduceMotion: reduceMotion), value: model.errorMessage)
        .onAppear {
            if model.saved == nil { isFocused = true }
        }
    }

    private func save() {
        guard model.canSave else { return }
        isFocused = false
        Task {
            guard await model.save(using: api) != nil else {
                Haptics.error()
                return
            }
            Haptics.success()
            isSettling = true
            AccessibilityNotification.Announcement("Saved to Idea Lab").post()
            // The track draws itself in (FirstIdea); then on to the account.
            try? await Task.sleep(for: Theme.Motion.doneHold)
            isSettling = false
            onSaved()
        }
    }
}

/// The saved idea as Home will show it: the creator's words, and the Stage
/// Track at Idea. With `drawsIn`, the track draws itself left to right
/// once it's on screen (a fade under Reduce Motion).
private struct FirstIdea: View {
    let title: String
    var drawsIn = false
    @State private var isDrawn = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var showsTrack: Bool { isDrawn || !drawsIn }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            Text(title)
                .font(Theme.Font.writing)
                .foregroundStyle(Theme.Palette.text)
                .fixedSize(horizontal: false, vertical: true)
            StageTrack(stage: .idea, size: .regular)
                .mask(alignment: .leading) {
                    Rectangle()
                        .scaleEffect(x: showsTrack || reduceMotion ? 1 : 0.001, anchor: .leading)
                }
                .opacity(reduceMotion && !showsTrack ? 0 : 1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .task {
            guard drawsIn, !isDrawn else { return }
            // One frame on screen first, so there's something to draw from.
            try? await Task.sleep(for: .milliseconds(50))
            withAnimation(reduceMotion ? .easeInOut(duration: Theme.Motion.base) : Theme.Motion.trackDrawIn) {
                isDrawn = true
            }
        }
    }
}

/// "Continue", a spinner while saving, then a check as it settles.
private struct ContinueLabel: View {
    let isSaving: Bool
    let isSaved: Bool

    var body: some View {
        Group {
            if isSaving {
                HStack(spacing: Theme.Space.sm) {
                    ProgressView().tint(Theme.Palette.onAccent)
                    Text("Saving…")
                }
            } else if isSaved {
                Label("Saved", systemImage: "checkmark")
            } else {
                Text("Continue")
            }
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Page two: an account, or not

private struct AccountChoicePage: View {
    let ideaTitle: String?
    let isSignedIn: Bool
    let onSignIn: () -> Void
    let onContinue: () -> Void

    var body: some View {
        OnboardingPage(
            title: isSignedIn ? "You're signed in" : "Sign in, or keep going",
            message: isSignedIn
                ? "Your work syncs with creatoros.onl and keeps working offline."
                : "Everything in CreatorOS works either way."
        ) {
            if let ideaTitle {
                FirstIdea(title: ideaTitle)
            }
        } actions: {
            if isSignedIn {
                Button {
                    onContinue()
                } label: {
                    Text("Continue").frame(maxWidth: .infinity)
                }
                .buttonStyle(.creatorPrimary)
            } else {
                Button {
                    onSignIn()
                } label: {
                    Text("Sign In").frame(maxWidth: .infinity)
                }
                .buttonStyle(.creatorPrimary)
                ChoiceCaption(signInMeaning)
                Button {
                    onContinue()
                } label: {
                    Text("Continue Without an Account").frame(maxWidth: .infinity)
                }
                .buttonStyle(.creatorSecondary)
                ChoiceCaption("Everything stays on this iPhone, next to sample videos. Nothing is sent anywhere. You can sign in later in Settings.")
            }
        }
    }

    private var signInMeaning: String {
        if let ideaTitle {
            return "\u{201C}\(ideaTitle)\u{201D} moves to your account and syncs with creatoros.onl. The sample videos stay behind."
        }
        return "What you make syncs with your creatoros.onl account. The sample videos stay behind."
    }
}

// MARK: - Page three: YouTube, signed in

private struct ChannelPage: View {
    let isConnected: Bool
    let onContinue: () -> Void

    @Environment(\.openURL) private var openURL

    var body: some View {
        OnboardingPage(
            title: "Connect your YouTube channel",
            message: "Your health score, channel numbers and the Analyst's read of each video come from YouTube. Everything else works without it."
        ) {
            if isConnected {
                Label("Connected", systemImage: "checkmark.circle.fill")
                    .font(Theme.Font.bodyLarge.weight(.medium))
                    .foregroundStyle(Theme.Palette.teal)
                    .transition(.opacity)
            }
        } actions: {
            if isConnected {
                Button {
                    onContinue()
                } label: {
                    Text("Continue").frame(maxWidth: .infinity)
                }
                .buttonStyle(.creatorPrimary)
            } else {
                Button {
                    openURL(AppConfig.settingsURL)
                } label: {
                    Label("Connect in Safari", systemImage: "safari")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.creatorPrimary)
                .accessibilityHint("Leaves the app for creatoros.onl in Safari")
                ChoiceCaption("YouTube's sign-in only works in Safari. Come back here when it's connected; this page updates.")
                Button {
                    onContinue()
                } label: {
                    Text("Not Now").frame(maxWidth: .infinity)
                }
                .buttonStyle(.creatorSecondary)
            }
        }
        .animation(Theme.Motion.snappy, value: isConnected)
    }
}

// MARK: - Pieces

/// Where you are in the flow. The current step stretches into a pill.
private struct StepDots: View {
    let step: FirstRun.Step
    let isSignedIn: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: Theme.Space.sm) {
            ForEach(FirstRun.Step.steps(isSignedIn: isSignedIn)) { dot in
                Capsule()
                    .fill(dot == step ? Theme.Palette.text : Theme.Palette.border)
                    .frame(
                        width: dot == step ? Theme.Onboarding.activeDotWidth : Theme.Onboarding.dot,
                        height: Theme.Onboarding.dot
                    )
            }
        }
        .animation(reduceMotion ? nil : Theme.Motion.snappy, value: step)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(step.position(isSignedIn: isSignedIn))
    }
}

#Preview("Idea") {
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

#Preview("Idea, AX5") {
    FirstRunView(onFinish: {})
        .environment(\.dynamicTypeSize, .accessibility5)
        .preferredColorScheme(.dark)
}
