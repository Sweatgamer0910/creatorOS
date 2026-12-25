//
//  MemoryInterviewView.swift
//  CreatorOS
//
//  The Channel Memory interview, in the first run's page style
//  (OnboardingPage): a short intro, then five questions, one per page.
//  Answers are the creator's own words, typed and shown in New York, and
//  saved word for word as Channel Memory entries; the intro says where to
//  see and change them later. Offered from a row on Home.
//

import SwiftUI

struct MemoryInterviewView: View {
    /// Called with the entries that were saved (empty if the person left).
    let onFinished: ([ChannelMemoryEntry]) -> Void

    @State private var model: MemoryInterviewModel
    @State private var hasStarted = false
    @State private var isConfirmingClose = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// `skipsIntro` goes straight to the first question, for when the
    /// screen before already explained the interview (the first-run flow).
    init(
        api: any CreatorAPI,
        skipsIntro: Bool = false,
        onFinished: @escaping ([ChannelMemoryEntry]) -> Void = { _ in }
    ) {
        self.onFinished = onFinished
        _hasStarted = State(initialValue: skipsIntro)
        _model = State(initialValue: MemoryInterviewModel(api: api))
    }

    var body: some View {
        NavigationStack {
            Group {
                if hasStarted {
                    InterviewQuestionScreen(model: model, onFinish: finish)
                        .transition(transition)
                } else {
                    InterviewIntro(onStart: start, onNotNow: close)
                        .transition(transition)
                }
            }
            .background(Theme.Palette.background)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") {
                        if model.answeredCount > 0 { isConfirmingClose = true } else { close() }
                    }
                    .disabled(model.isSaving)
                    .confirmationDialog("Keep your answers?", isPresented: $isConfirmingClose, titleVisibility: .visible) {
                        Button("Save Answers So Far") { finish() }
                        Button("Discard Answers", role: .destructive, action: close)
                    } message: {
                        Text("You can always add or change these later in Settings > Channel Memory.")
                    }
                }
            }
            .alert("Couldn't save your answers", isPresented: isShowingError, presenting: model.errorMessage) { _ in
                Button("Try Again") { finish() }
                Button("Cancel", role: .cancel) {}
            } message: { message in
                Text("\(message) Answers that did save are kept.")
            }
        }
        .interactiveDismissDisabled(model.answeredCount > 0 || model.isSaving)
    }

    private var transition: AnyTransition {
        reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .trailing))
    }

    private var isShowingError: Binding<Bool> {
        Binding(get: { model.errorMessage != nil }, set: { if !$0 { model.errorMessage = nil } })
    }

    private func start() {
        withAnimation(Theme.Motion.standard(reduceMotion: reduceMotion)) { hasStarted = true }
    }

    private func finish() {
        Task {
            if await model.finish() { close() }
        }
    }

    /// Reports whatever was saved (possibly nothing), then leaves.
    private func close() {
        onFinished(model.saved)
        dismiss()
    }
}

// MARK: - Intro

private struct InterviewIntro: View {
    let onStart: () -> Void
    let onNotNow: () -> Void

    var body: some View {
        OnboardingPage(
            title: "Teach your team your voice",
            message: "Five short questions, about 3 minutes. Every teammate reads your answers before they write, so drafts sound like you."
        ) {
            Label("Saved exactly as you write them. See, change or delete any answer in Settings › Channel Memory.", systemImage: "eye")
                .font(Theme.Font.body)
                .foregroundStyle(Theme.Palette.textMuted)
                .fixedSize(horizontal: false, vertical: true)
        } actions: {
            Button {
                onStart()
            } label: {
                Text("Start").frame(maxWidth: .infinity)
            }
            .buttonStyle(.creatorPrimary)
            Button {
                onNotNow()
            } label: {
                Text("Not Now").frame(maxWidth: .infinity)
            }
            .buttonStyle(.creatorSecondary)
        }
    }
}

// MARK: - Question

/// One question per page, in the first run's page style. The answer is
/// the creator's own words, so it's set in New York.
private struct InterviewQuestionScreen: View {
    @Bindable var model: MemoryInterviewModel
    let onFinish: () -> Void

    @FocusState private var isFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            ProgressView(value: Double(model.question.id + 1), total: Double(MemoryInterviewModel.questions.count))
                .tint(Theme.Palette.accent)
                .padding(.horizontal, Theme.Space.lg)
                .accessibilityLabel(model.progressLabel)
            OnboardingPage(title: model.question.prompt, message: model.question.hint) {
                WritingField(
                    placeholder: model.question.placeholder,
                    text: $model.currentAnswer,
                    lines: 3...12,
                    focus: $isFocused
                )
                .accessibilityLabel(model.question.prompt)
            } actions: {
                InterviewControls(model: model, onFinish: onFinish)
            }
            // A fresh page per question, so it slides in as new.
            .id(model.question.id)
            .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .trailing)))
        }
        .animation(Theme.Motion.standard(reduceMotion: reduceMotion), value: model.question.id)
        .onAppear { isFocused = true }
    }
}

private struct InterviewControls: View {
    @Bindable var model: MemoryInterviewModel
    let onFinish: () -> Void

    var body: some View {
        AdaptiveHStack(spacing: Theme.Space.md) {
            if !model.isFirst {
                Button {
                    model.back()
                } label: {
                    Text("Back").frame(maxWidth: .infinity)
                }
                .buttonStyle(.creatorSecondary)
            }
            Button {
                advance()
            } label: {
                Group {
                    if model.isSaving {
                        HStack(spacing: Theme.Space.sm) {
                            ProgressView().tint(Theme.Palette.onAccent)
                            Text("Saving…")
                        }
                    } else {
                        Text(primaryTitle)
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.creatorPrimary)
            .disabled(model.isSaving)
        }
    }

    /// "Skip" when the answer is empty, so skipping is always one tap and
    /// always honest about what it does.
    private var primaryTitle: String {
        if model.isLast {
            return model.answeredCount == 0 ? "Finish" : "Save Answers"
        }
        return model.currentHasAnswer ? "Next" : "Skip"
    }

    private func advance() {
        if model.isLast { onFinish() } else { model.next() }
    }
}

#Preview("Interview") {
    MemoryInterviewView(api: MockCreatorAPI(latency: .zero))
        .preferredColorScheme(.dark)
}
