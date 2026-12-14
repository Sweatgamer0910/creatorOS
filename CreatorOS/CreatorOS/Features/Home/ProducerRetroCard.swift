//
//  ProducerRetroCard.swift
//  CreatorOS
//
//  A week after a video goes out, the Producer asks three short questions
//  on Home. The card asks; the sheet holds the answers, which are saved to
//  Channel Memory word for word as the creator's own notes. Skipping is
//  one tap and never asked again.
//

import SwiftUI

struct ProducerRetroCard: View {
    let video: ProducerRetro.Video
    let onAnswer: () -> Void
    let onSkip: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            AdaptiveHStack(alignment: .top, spacing: Theme.Space.sm) {
                TeammateGlyph(teammate: .producer)
                VStack(alignment: .leading, spacing: Theme.Space.xs) {
                    Eyebrow(text: "A week since it went out")
                    Text(video.title)
                        .font(Theme.Font.h3)
                        .foregroundStyle(Theme.Palette.text)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Three quick questions while it's fresh. Your answers go to Channel Memory as your own notes, so the team can learn from them.")
                        .font(Theme.Font.body)
                        .foregroundStyle(Theme.Palette.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .accessibilityElement(children: .combine)

            ViewThatFits(in: .horizontal) {
                HStack(spacing: Theme.Space.sm) { buttons }
                VStack(alignment: .leading, spacing: Theme.Space.sm) { buttons }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }

    @ViewBuilder
    private var buttons: some View {
        Button("Answer", action: onAnswer)
            .buttonStyle(.creatorPrimary)
        Button("Not This One", action: onSkip)
            .font(Theme.Font.body)
            .foregroundStyle(Theme.Palette.textMuted)
            .frame(minHeight: Theme.Size.minTapTarget)
            .accessibilityHint("The Producer won't ask about this video again")
    }
}

/// The three questions. Any can be left blank; only answers are saved.
struct ProducerRetroSheet: View {
    let video: ProducerRetro.Video
    /// Saves; reports each answer that went in. Throws if one didn't.
    let save: ([ProducerRetro.Question: String], (ProducerRetro.Question) -> Void) async throws -> Void

    @State private var answers: [ProducerRetro.Question: String] = [:]
    @State private var isSaving = false
    @State private var errorMessage: String?
    @Environment(\.dismiss) private var dismiss

    private var hasAnswers: Bool {
        !ProducerRetro.entries(for: answers, title: video.title).isEmpty
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.base) {
                    Text(video.title)
                        .font(Theme.Font.h2)
                        .foregroundStyle(Theme.Palette.text)
                        .fixedSize(horizontal: false, vertical: true)
                    ForEach(ProducerRetro.Question.allCases) { question in
                        RetroQuestionField(question: question, text: binding(for: question))
                    }
                    Text("Saved word for word to Channel Memory as your notes. Change or delete them any time in Settings › Channel Memory.")
                        .font(Theme.Font.caption)
                        .foregroundStyle(Theme.Palette.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(Theme.Space.base)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Theme.Palette.background)
            .navigationTitle("The Producer asks")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .disabled(isSaving)
                }
                ToolbarItem(placement: .confirmationAction) {
                    if isSaving {
                        ProgressView().accessibilityLabel("Saving")
                    } else {
                        Button("Save", action: submit)
                            .disabled(!hasAnswers)
                    }
                }
            }
            .alert("Couldn't save your answers", isPresented: isShowingError, presenting: errorMessage) { _ in
                Button("Try Again", action: submit)
                Button("Cancel", role: .cancel) {}
            } message: { message in
                Text("\(message) Answers that did save are kept.")
            }
        }
        .interactiveDismissDisabled(hasAnswers || isSaving)
    }

    private func binding(for question: ProducerRetro.Question) -> Binding<String> {
        Binding(get: { answers[question] ?? "" }, set: { answers[question] = $0 })
    }

    private var isShowingError: Binding<Bool> {
        Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })
    }

    private func submit() {
        isSaving = true
        Task {
            defer { isSaving = false }
            do {
                // Answers that are in leave the form, so a retry doesn't
                // save them twice.
                try await save(answers) { answers[$0] = nil }
                Haptics.success()
                dismiss()
            } catch {
                Haptics.error()
                errorMessage = ChannelMemoryModel.message(for: error)
            }
        }
    }
}

private struct RetroQuestionField: View {
    let question: ProducerRetro.Question
    @Binding var text: String

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            Text(question.prompt)
                .font(Theme.Font.h3)
                .foregroundStyle(Theme.Palette.text)
                .accessibilityAddTraits(.isHeader)
            TextField(question.placeholder, text: $text, axis: .vertical)
                .font(Theme.Font.bodyLarge)
                .foregroundStyle(Theme.Palette.text)
                .lineLimit(2...)
                .accessibilityLabel(question.prompt)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }
}

#Preview("Producer retro") {
    @Previewable @State var isAsking = false
    let video = ProducerRetro.Video(id: "item:c5", title: "I tried posting every day for 30 days", publishedOn: .now)
    ScrollView {
        ProducerRetroCard(video: video, onAnswer: { isAsking = true }, onSkip: {})
            .padding(Theme.Space.base)
    }
    .background(Theme.Palette.background)
    .sheet(isPresented: $isAsking) {
        ProducerRetroSheet(video: video) { _, _ in }
    }
    .preferredColorScheme(.dark)
}

#Preview("Producer retro questions") {
    ProducerRetroSheet(
        video: ProducerRetro.Video(id: "item:c5", title: "I tried posting every day for 30 days", publishedOn: .now)
    ) { _, _ in }
    .preferredColorScheme(.dark)
}
