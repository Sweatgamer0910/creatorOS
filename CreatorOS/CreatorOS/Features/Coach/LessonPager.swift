//
//  LessonPager.swift
//  CreatorOS
//
//  The Analyst's lessons, one at a time, in the shared ProposalDeck: one
//  amber "Save to Memory", with Edit and Skip as quiet buttons, and
//  Compare to read them side by side. A saved lesson shows its done state,
//  holds a moment, then the next takes its place. A skip can be undone for
//  a few seconds.
//

import SwiftUI

struct LessonPager: View {
    let model: VideoAnalysisModel
    let onEdit: (AnalystLesson) -> Void

    /// The lesson showing its done state before the deck moves on.
    @State private var justSaved: AnalystLesson.ID?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Lessons still to review, plus the one holding its done state.
    private var deck: [AnalystLesson] {
        model.lessons.filter { model.state(of: $0) == .proposed || $0.id == justSaved }
    }

    private var savedCount: Int {
        model.lessons.filter { model.state(of: $0) == .saved }.count
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            AdaptiveHStack(spacing: Theme.Space.sm) {
                TeammateGlyph(teammate: .analyst)
                SectionHeader("Lessons from the Analyst")
            }
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onChange(of: model.lastSaved) { _, saved in
            guard let saved else { return }
            showDone(saved)
        }
    }

    @ViewBuilder
    private var content: some View {
        if !model.availability.isReady {
            TeamUnavailableView(availability: model.availability)
        } else if !model.canWriteLessons {
            Label {
                Text("Lessons come once this video has a \(VideoComparison.windowDays)-day comparison to learn from. Until then there's nothing fair to learn from.")
                    .fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: "hourglass").accessibilityHidden(true)
            }
            .font(Theme.Font.body)
            .foregroundStyle(Theme.Palette.textMuted)
        } else {
            if let streaming = model.streaming {
                TeammatePresence(teammate: .analyst, activity: "reading the numbers")
                if !streaming.isEmpty { StreamingText(text: streaming) }
            }
            if !deck.isEmpty {
                ProposalDeck(
                    items: deck,
                    noun: "lesson",
                    primaryTitle: "Save to Memory",
                    compareText: \.text,
                    doneLabel: { model.state(of: $0) == .saved ? "Saved to Channel Memory" : nil },
                    onPrimary: save,
                    onEdit: onEdit,
                    onSkip: skip,
                    undo: undo
                ) { lesson in
                    LessonPage(lesson: lesson, isSample: model.usesSampleAnswers)
                }
                .cardSurface()
            } else {
                if let undo { UndoLine(text: undo.text, onUndo: undo.action) }
                if !model.isWriting { finished }
            }
            if let failure = model.failure {
                Label(failure, systemImage: "exclamationmark.triangle")
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
            }
        }
    }

    private var undo: (text: String, action: () -> Void)? {
        guard model.recentlySkipped != nil else { return nil }
        let model = model
        return (text: "Lesson skipped.", action: { model.undoSkip() })
    }

    // MARK: Actions

    private func save(_ lesson: AnalystLesson) {
        Task {
            do {
                try await model.save(lesson)
            } catch {
                model.errorMessage = ChannelMemoryModel.message(for: error)
            }
        }
    }

    private func skip(_ lesson: AnalystLesson) {
        withAnimation(Theme.Motion.standard(reduceMotion: reduceMotion)) {
            model.dismiss(lesson)
        }
    }

    /// Shows the saved lesson done, holds, then lets the next take its place.
    private func showDone(_ id: AnalystLesson.ID) {
        justSaved = id
        Task {
            try? await Task.sleep(for: Theme.Motion.doneHold)
            withAnimation(Theme.Motion.standard(reduceMotion: reduceMotion)) {
                if justSaved == id { justSaved = nil }
            }
        }
    }

    /// Every lesson reviewed.
    private var finished: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            if model.lessons.isEmpty {
                Text("The Analyst writes one to three lessons from the numbers above, and nothing else. Keep the ones that ring true.")
            } else {
                Label {
                    Text(savedCount == 0
                         ? "You've been through every lesson. None saved this time."
                         : "You've been through every lesson. \(savedCount) saved to Channel Memory, where the team reads them.")
                } icon: {
                    Image(systemName: "checkmark.circle").accessibilityHidden(true)
                }
            }
            Button(model.lessons.isEmpty ? "Ask the Analyst for Lessons" : "New Lessons",
                   systemImage: Teammate.analyst.systemImage,
                   action: model.askForLessons)
                .buttonStyle(.creatorSecondary)
        }
        .font(Theme.Font.body)
        .foregroundStyle(Theme.Palette.textMuted)
        .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - One lesson

/// The Analyst's label, the lesson, and the numbers it came from in full.
private struct LessonPage: View {
    let lesson: AnalystLesson
    let isSample: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            AdaptiveHStack(spacing: Theme.Space.sm) {
                InsightBadge(kind: lesson.kind, confidence: lesson.confidence)
                if isSample {
                    Text("Sample")
                        .font(Theme.Font.eyebrow)
                        .foregroundStyle(Theme.Palette.textMuted)
                }
            }
            Text(lesson.text)
                .font(Theme.Font.bodyLarge)
                .foregroundStyle(Theme.Palette.text)
                .fixedSize(horizontal: false, vertical: true)
            EvidenceLine(evidence: lesson.evidence)
        }
    }
}

#Preview("Lesson pager") {
    let model = VideoAnalysisModel(
        video: SampleData.publishedVideos[1], all: SampleData.publishedVideos,
        api: MockCreatorAPI(latency: .zero), engine: MockTeamEngine(wordDelay: .zero)
    )
    ScrollView {
        LessonPager(model: model, onEdit: { _ in })
            .padding(Theme.Space.base)
    }
    .background(Theme.Palette.background)
    .task { model.askForLessons() }
    .preferredColorScheme(.dark)
}
