//
//  AskAboutThisView.swift
//  CreatorOS
//
//  "Ask about this" (Labs, off by default): three questions code picked
//  because these numbers can answer them, and a field for your own. The
//  answer is one labeled card (what, the evidence, one next step, Save to
//  Memory). When the numbers can't answer, it says so and says what
//  would. Asking again replaces the card; earlier questions reopen from a
//  list. No running chat.
//

import SwiftUI

struct AskSection: View {
    let subject: AskSubject
    /// The numbers are sample data (signed out), so the card says Sample.
    let isSampleData: Bool
    /// For the "Open video" next step on channel detail.
    var onOpenVideo: ((PublishedVideo.ID) -> Void)?

    @Environment(\.creatorAPI) private var api
    @Environment(\.teamEngine) private var engine
    @Environment(\.localStore) private var store
    @State private var model: AskModel?

    var body: some View {
        Group {
            if let model {
                AskContent(model: model, isSampleData: isSampleData, onOpenVideo: onOpenVideo)
            }
        }
        .task {
            if model == nil {
                model = AskModel(
                    subject: subject, api: api, engine: engine,
                    history: .history(for: store?.owner ?? .device)
                )
            }
        }
        .onChange(of: subject) { _, subject in model?.subject = subject }
    }
}

private struct AskContent: View {
    @Bindable var model: AskModel
    let isSampleData: Bool
    let onOpenVideo: ((PublishedVideo.ID) -> Void)?

    @State private var isStartingIdea = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            AdaptiveHStack(spacing: Theme.Space.sm) {
                TeammateGlyph(teammate: .analyst)
                SectionHeader("Ask About This")
            }
            if !model.availability.isReady {
                Text("Without Apple Intelligence here, answers are in CreatorOS's own plain words.")
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let asking = model.asking {
                AskWorking(question: asking, streaming: model.streaming ?? "")
            } else if let entry = model.shown {
                AskAnswerView(
                    entry: entry,
                    isSample: isSampleData || entry.answer.author == .sample,
                    onStep: perform,
                    onSave: { Task { await model.saveToMemory(entry) } }
                )
                .transition(.opacity)
            }
            if model.suggestions.isEmpty && model.shown == nil && !model.isAsking {
                Text("There's nothing these numbers can answer yet. Once YouTube has counted a few days, questions appear here.")
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            AskSuggestions(questions: model.suggestions, isDisabled: model.isAsking, onAsk: model.ask)
            AskField(model: model)
            if !model.earlier.isEmpty {
                AskEarlier(entries: model.earlier, isDisabled: model.isAsking, onShow: model.show)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(reduceMotion ? nil : Theme.Motion.premiumOut, value: model.shown?.id)
        .sheet(isPresented: $isStartingIdea) {
            QuickIdeaSheet(
                onSave: { await model.saveIdea($0) },
                failureMessage: { model.errorMessage.take() },
                placeholder: "What's the next video?",
                footer: "Saved to Idea Lab, with a note of the question it came from."
            )
        }
        .alert("Couldn't save", isPresented: isShowingError, presenting: model.errorMessage) { _ in
            Button("OK", role: .cancel) {}
        } message: { Text($0) }
    }

    private func perform(_ step: AskNextStep) {
        switch step {
        case .startIdea: isStartingIdea = true
        case .openVideo(let id, _): onOpenVideo?(id)
        }
    }

    /// Errors from the idea sheet show inside it.
    private var isShowingError: Binding<Bool> {
        Binding(
            get: { model.errorMessage != nil && !isStartingIdea },
            set: { if !$0 { model.errorMessage = nil } }
        )
    }
}

// MARK: - While the Analyst words it

private struct AskWorking: View {
    let question: String
    let streaming: String

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            Text(question)
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.textMuted)
                .fixedSize(horizontal: false, vertical: true)
            TeammatePresence(teammate: .analyst, activity: "wording the answer")
            if !streaming.isEmpty { StreamingText(text: streaming) }
        }
    }
}

// MARK: - The answer

private struct AskAnswerView: View {
    let entry: AskEntry
    let isSample: Bool
    let onStep: (AskNextStep) -> Void
    let onSave: () -> Void

    var body: some View {
        if let limit = entry.answer.limit {
            AskLimitView(question: entry.question, limit: limit)
        } else {
            AskAnswerCard(entry: entry, isSample: isSample, onStep: onStep, onSave: onSave)
        }
    }
}

/// What, why (the evidence), one next step, and Save to Memory.
private struct AskAnswerCard: View {
    let entry: AskEntry
    let isSample: Bool
    let onStep: (AskNextStep) -> Void
    let onSave: () -> Void

    private var answer: AskAnswer { entry.answer }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            Text(entry.question)
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.textMuted)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel("You asked: \(entry.question)")
            AdaptiveHStack(spacing: Theme.Space.sm) {
                InsightBadge(kind: answer.kind, confidence: answer.confidence)
                Text(byline)
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
            }
            Text(answer.text)
                .font(Theme.Font.bodyLarge)
                .foregroundStyle(Theme.Palette.text)
                .fixedSize(horizontal: false, vertical: true)
            EvidenceLine(evidence: answer.evidence)
            VStack(alignment: .leading, spacing: Theme.Space.sm) {
                if let step = answer.nextStep {
                    Button(step.title, systemImage: step.systemImage) { onStep(step) }
                        .buttonStyle(.creatorPrimary)
                }
                if entry.isSaved {
                    Label("Saved to Channel Memory", systemImage: "checkmark.circle")
                        .font(Theme.Font.body)
                        .foregroundStyle(Theme.Palette.teal)
                        .frame(minHeight: Theme.Size.minTapTarget)
                } else {
                    Button("Save to Memory", systemImage: "brain", action: onSave)
                        .buttonStyle(.creatorSecondary)
                }
            }
        }
        .cardSurface()
    }

    /// Who worded it, and whether the numbers are a sample.
    private var byline: String {
        let who = switch answer.author {
        case .analyst: "Worded by the Analyst"
        case .sample: "Sample wording"
        case .code: "From your numbers"
        }
        return isSample && answer.author != .sample ? "\(who) · Sample" : who
    }
}

/// The numbers can't answer: why, and what would. Not a card: nothing here
/// can be tapped.
private struct AskLimitView: View {
    let question: String
    let limit: AskLimit

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            Text(question)
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.textMuted)
                .accessibilityLabel("You asked: \(question)")
            Label {
                Text(limit.reason)
                    .foregroundStyle(Theme.Palette.text)
            } icon: {
                Image(systemName: "questionmark.circle")
                    .foregroundStyle(Theme.Palette.textMuted)
                    .accessibilityHidden(true)
            }
            .font(Theme.Font.bodyLarge)
            Text("What would: \(limit.wouldAnswer)")
                .font(Theme.Font.body)
                .foregroundStyle(Theme.Palette.textMuted)
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Asking

/// The three questions code picked, as one group of rows.
private struct AskSuggestions: View {
    let questions: [AskQuestion]
    let isDisabled: Bool
    let onAsk: (AskQuestion) -> Void

    var body: some View {
        if !questions.isEmpty {
            RowGroup(questions, id: \.self) { question in
                Button { onAsk(question) } label: {
                    Label {
                        Text(question.text)
                            .foregroundStyle(Theme.Palette.text)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } icon: {
                        Image(systemName: "questionmark.bubble")
                            .foregroundStyle(Theme.Palette.textMuted)
                    }
                    .font(Theme.Font.body)
                    .fixedSize(horizontal: false, vertical: true)
                }
                .buttonStyle(.plain)
                .disabled(isDisabled)
            }
            .accessibilityLabel("Suggested questions")
        }
    }
}

private struct AskField: View {
    @Bindable var model: AskModel
    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(alignment: .bottom, spacing: Theme.Space.xs) {
            TextField("Ask about these numbers", text: $model.draft, axis: .vertical)
                .font(Theme.Font.bodyLarge)
                .foregroundStyle(Theme.Palette.text)
                .lineLimit(1...4)
                .submitLabel(.send)
                .focused($isFocused)
                .onSubmit(model.askDraft)
                .padding(.vertical, Theme.Space.sm)
                .accessibilityHint("Answers come only from YouTube's public counts.")
            Button {
                isFocused = false
                model.askDraft()
            } label: {
                Image(systemName: "arrow.up.circle.fill")
                    .font(Theme.Font.h2)
                    .foregroundStyle(model.canAskDraft ? Theme.Palette.text : Theme.Palette.textMuted)
                    .frame(minWidth: Theme.Size.minTapTarget, minHeight: Theme.Size.minTapTarget)
            }
            .buttonStyle(.borderless)
            .disabled(!model.canAskDraft)
            .accessibilityLabel("Ask")
        }
        .padding(.leading, Theme.Space.base)
        .padding(.trailing, Theme.Space.xs)
        .padding(.vertical, Theme.Space.xs)
        .background(RoundedRectangle(cornerRadius: Theme.Radius.lg).fill(Theme.Palette.surfaceRaised))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.lg).strokeBorder(Theme.Palette.border, lineWidth: Theme.Stroke.hairline))
    }
}

/// The last questions about this video, kept on this iPhone.
private struct AskEarlier: View {
    let entries: [AskEntry]
    let isDisabled: Bool
    let onShow: (AskEntry) -> Void

    var body: some View {
        DisclosureGroup {
            RowGroup(entries, id: \.id) { entry in
                Button { onShow(entry) } label: {
                    VStack(alignment: .leading, spacing: Theme.Space.xs) {
                        Text(entry.question)
                            .font(Theme.Font.body)
                            .foregroundStyle(Theme.Palette.text)
                        Text(entry.askedAt.formatted(.relative(presentation: .named)))
                            .font(Theme.Font.caption)
                            .foregroundStyle(Theme.Palette.textMuted)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                }
                .buttonStyle(.plain)
                .disabled(isDisabled)
                .accessibilityHint("Shows that answer")
            }
            .padding(.top, Theme.Space.sm)
        } label: {
            Text("Earlier Questions (\(entries.count))")
                .font(Theme.Font.body)
                .foregroundStyle(Theme.Palette.textMuted)
        }
        .tint(Theme.Palette.textMuted)
    }
}

private extension Optional {
    /// Reads the value once and clears it.
    mutating func take() -> Wrapped? {
        defer { self = nil }
        return self
    }
}

// MARK: - Previews

private func askPreview(
    _ subject: AskSubject, engine: any TeamEngine = MockTeamEngine(wordDelay: .zero)
) -> some View {
    ScrollView {
        AskSection(subject: subject, isSampleData: true)
            .padding(Theme.Space.base)
    }
    .background(Theme.Palette.background)
    .environment(\.creatorAPI, MockCreatorAPI(latency: .zero))
    .environment(\.teamEngine, engine)
    .preferredColorScheme(.dark)
}

#Preview("Video") {
    askPreview(.video(SampleData.publishedVideos[1], all: SampleData.publishedVideos))
}

#Preview("Channel") {
    askPreview(.channel(history: SampleData.dashboard.history, videos: SampleData.publishedVideos))
}

#Preview("No Apple Intelligence") {
    askPreview(
        .video(SampleData.publishedVideos[1], all: SampleData.publishedVideos),
        engine: UnavailableTeamEngine(availability: .appleIntelligenceOff)
    )
}

#Preview("No channel") {
    askPreview(.channel(history: [], videos: []))
}

#Preview("AX5") {
    askPreview(.video(SampleData.publishedVideos[1], all: SampleData.publishedVideos))
        .dynamicTypeSize(.accessibility5)
}

/// Previews only: a model that has already been asked something.
private struct AskedPreview: View {
    let ask: (AskModel) -> Void
    var engine: any TeamEngine = MockTeamEngine(wordDelay: .zero)
    @State private var model: AskModel?

    var body: some View {
        ScrollView {
            if let model {
                AskContent(model: model, isSampleData: true, onOpenVideo: nil)
                    .padding(Theme.Space.base)
            }
        }
        .background(Theme.Palette.background)
        .task {
            let history = AskHistory(owner: .device, defaults: UserDefaults(suiteName: "ask-preview") ?? .standard)
            history.wipe()
            let model = AskModel(
                subject: .video(SampleData.publishedVideos[1], all: SampleData.publishedVideos),
                api: MockCreatorAPI(latency: .zero), engine: engine, history: history
            )
            ask(model)
            self.model = model
        }
        .preferredColorScheme(.dark)
    }
}

#Preview("Answered") {
    AskedPreview { $0.ask(.firstWeek) }
}

#Preview("Asked why") {
    AskedPreview { model in
        model.draft = "Why did this one do better than usual?"
        model.askDraft()
    }
}

#Preview("Can't answer") {
    AskedPreview { model in
        model.draft = "What was its click-through rate?"
        model.askDraft()
    }
}

#Preview("Answered, no Apple Intelligence") {
    AskedPreview(ask: { $0.ask(.videoGrowth) }, engine: UnavailableTeamEngine(availability: .deviceNotEligible))
}
