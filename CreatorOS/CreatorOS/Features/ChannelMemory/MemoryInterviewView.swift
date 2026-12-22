//
//  MemoryInterviewView.swift
//  CreatorOS
//
//  The onboarding interview: a short intro, then five questions, one per
//  screen in large type. Answers are saved word for word as Channel Memory
//  entries, and the intro says where to see and change them later.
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
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.lg) {
                SectionHeader("Channel Memory")
                Text("Teach your team your channel")
                    .font(Theme.Font.display)
                    .foregroundStyle(Theme.Palette.text)
                    .accessibilityAddTraits(.isHeader)
                Text("Five short questions. Every teammate reads your answers before they write, so drafts sound like you and skip what you'd never do.")
                    .font(Theme.Font.bodyLarge)
                    .foregroundStyle(Theme.Palette.textMuted)
                Label("Your answers are saved exactly as you write them. You can see, change or delete every one in Settings > Channel Memory.", systemImage: "eye")
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Palette.text)
                    .cardSurface()
                Text("Takes about 3 minutes. Skip any question.")
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
                VStack(spacing: Theme.Space.md) {
                    Button("Start", action: onStart)
                        .buttonStyle(PrimaryButtonStyle())
                        .frame(maxWidth: .infinity)
                    Button("Not Now", action: onNotNow)
                        .buttonStyle(SecondaryButtonStyle())
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(Theme.Space.lg)
        }
    }
}

// MARK: - Question

private struct InterviewQuestionScreen: View {
    @Bindable var model: MemoryInterviewModel
    let onFinish: () -> Void

    @FocusState private var isFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.lg) {
            ProgressView(value: Double(model.question.id + 1), total: Double(MemoryInterviewModel.questions.count))
                .tint(Theme.Palette.accent)
                .accessibilityLabel(model.progressLabel)
            ScrollView {
                QuestionContent(model: model, isFocused: $isFocused)
                    // A fresh view per question, so it slides in as new.
                    .id(model.question.id)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .trailing)))
            }
            .scrollDismissesKeyboard(.interactively)
            InterviewControls(model: model, onFinish: onFinish)
        }
        .padding(Theme.Space.lg)
        .animation(Theme.Motion.standard(reduceMotion: reduceMotion), value: model.question.id)
        .onAppear { isFocused = true }
        .sensoryFeedback(.selection, trigger: model.question.id)
    }
}

private struct QuestionContent: View {
    @Bindable var model: MemoryInterviewModel
    var isFocused: FocusState<Bool>.Binding

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.base) {
            // Progress, not a section: a plain muted line.
            Text(model.progressLabel)
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.textMuted)
            Text(model.question.prompt)
                .font(Theme.Font.display)
                .foregroundStyle(Theme.Palette.text)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text(model.question.hint)
                .font(Theme.Font.bodyLarge)
                .foregroundStyle(Theme.Palette.textMuted)
                .fixedSize(horizontal: false, vertical: true)
            TextField(model.question.placeholder, text: $model.currentAnswer, axis: .vertical)
                .font(Theme.Font.h2)
                .foregroundStyle(Theme.Palette.text)
                .lineLimit(3...12)
                .focused(isFocused)
                .accessibilityLabel(model.question.prompt)
                .cardSurface()
        }
    }
}

private struct InterviewControls: View {
    @Bindable var model: MemoryInterviewModel
    let onFinish: () -> Void

    var body: some View {
        HStack(spacing: Theme.Space.md) {
            if !model.isFirst {
                Button("Back") { model.back() }
                    .buttonStyle(SecondaryButtonStyle())
            }
            Spacer(minLength: 0)
            Button(action: advance) {
                if model.isSaving {
                    ProgressView().tint(Theme.Palette.onAccent)
                } else {
                    Text(primaryTitle)
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(model.isSaving)
            .accessibilityLabel(model.isSaving ? "Saving" : primaryTitle)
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
