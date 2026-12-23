//
//  LessonPager.swift
//  CreatorOS
//
//  The Analyst's lessons, one at a time: one amber "Save to Memory", with
//  Edit and Skip as quiet buttons. A saved lesson shows its done state,
//  holds a moment, then moves on. Prompt 53 turns this into a shared
//  component; until then it reads VideoAnalysisModel directly.
//

import SwiftUI

struct LessonPager: View {
    let model: VideoAnalysisModel
    let onEdit: (AnalystLesson) -> Void

    @State private var currentID: AnalystLesson.ID?
    /// The lesson showing its done state before the pager moves on.
    @State private var justSaved: AnalystLesson.ID?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Lessons still in the pager: skipped ones leave it.
    private var visible: [AnalystLesson] {
        model.lessons.filter { model.state(of: $0) != .dismissed }
    }

    private var unreviewed: [AnalystLesson] {
        visible.filter { model.state(of: $0) == .proposed }
    }

    /// The lesson on show: the chosen one while it's still in the pager,
    /// else the first not yet reviewed.
    private var current: AnalystLesson? {
        if let currentID, let lesson = visible.first(where: { $0.id == currentID }),
           model.state(of: lesson) == .proposed || lesson.id == justSaved {
            return lesson
        }
        return unreviewed.first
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
            if let lesson = current {
                pagerHeader(for: lesson)
                LessonPage(
                    lesson: lesson,
                    isSaved: model.state(of: lesson) == .saved,
                    isSample: model.usesSampleAnswers,
                    onSave: { save(lesson) },
                    onEdit: { onEdit(lesson) },
                    onSkip: { skip(lesson) }
                )
                .id(lesson.id)
                .transition(.opacity)
            } else if !model.isWriting {
                finished
            }
            if let failure = model.failure {
                Label(failure, systemImage: "exclamationmark.triangle")
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
            }
        }
    }

    // MARK: Paging

    /// "Lesson 2 of 3" with quiet previous and next.
    private func pagerHeader(for lesson: AnalystLesson) -> some View {
        let index = visible.firstIndex { $0.id == lesson.id } ?? 0
        return HStack(spacing: Theme.Space.xs) {
            Text("Lesson \(index + 1) of \(visible.count)")
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.textMuted)
            Spacer(minLength: 0)
            if visible.count > 1 {
                pageButton("Previous Lesson", systemImage: "chevron.left", target: index - 1)
                pageButton("Next Lesson", systemImage: "chevron.right", target: index + 1)
            }
        }
    }

    private func pageButton(_ label: String, systemImage: String, target: Int) -> some View {
        Button {
            Haptics.selection()
            go(to: visible[target].id)
        } label: {
            Image(systemName: systemImage)
                .frame(width: Theme.Size.minTapTarget, height: Theme.Size.minTapTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(.creatorQuiet)
        .disabled(!visible.indices.contains(target) || justSaved != nil)
        .accessibilityLabel(label)
    }

    private func go(to id: AnalystLesson.ID?) {
        withAnimation(Theme.Motion.standard(reduceMotion: reduceMotion)) { currentID = id }
    }

    /// The next lesson still to review after this one, wrapping round.
    private func next(after id: AnalystLesson.ID) -> AnalystLesson.ID? {
        guard let start = visible.firstIndex(where: { $0.id == id }) else { return unreviewed.first?.id }
        let ordered = visible[visible.index(after: start)...] + visible[..<start]
        return ordered.first { model.state(of: $0) == .proposed && $0.id != id }?.id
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
        let upcoming = next(after: lesson.id)
        withAnimation(Theme.Motion.standard(reduceMotion: reduceMotion)) {
            model.dismiss(lesson)
            currentID = upcoming
        }
    }

    /// Shows the saved lesson done, holds, then moves on.
    private func showDone(_ id: AnalystLesson.ID) {
        let upcoming = next(after: id)
        currentID = id
        justSaved = id
        Task {
            try? await Task.sleep(for: Theme.Motion.doneHold)
            withAnimation(Theme.Motion.standard(reduceMotion: reduceMotion)) {
                justSaved = nil
                currentID = upcoming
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

private struct LessonPage: View {
    let lesson: AnalystLesson
    let isSaved: Bool
    let isSample: Bool
    let onSave: () -> Void
    let onEdit: () -> Void
    let onSkip: () -> Void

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
            if !lesson.evidence.isEmpty {
                Label(lesson.evidence.joined(separator: "\n"), systemImage: "chart.bar.doc.horizontal")
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if isSaved {
                Label("Saved to Channel Memory", systemImage: "checkmark.circle.fill")
                    .font(Theme.Font.body.weight(.medium))
                    .foregroundStyle(Theme.Palette.teal)
                    .frame(minHeight: Theme.Size.minTapTarget)
                    .transition(.opacity)
            } else {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: Theme.Space.sm) { buttons }
                    VStack(alignment: .leading, spacing: Theme.Space.sm) { buttons }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }

    @ViewBuilder
    private var buttons: some View {
        Button("Save to Memory", action: onSave)
            .buttonStyle(.creatorPrimary)
        Button("Edit", action: onEdit)
            .buttonStyle(.creatorQuiet)
        Button("Skip", action: onSkip)
            .buttonStyle(.creatorQuiet)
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
