//
//  VideoAnalysisView.swift
//  CreatorOS
//
//  One published video with the Analyst: YouTube's own counts with their
//  "as of" date, a same-age comparison with earlier videos in plain
//  numbers, and lessons the creator can keep. No scores, and the only chart
//  is YouTube's real captures.
//

import Charts
import SwiftUI

struct VideoAnalysisView: View {
    let video: PublishedVideo
    let all: [PublishedVideo]

    @Environment(\.creatorAPI) private var api
    @Environment(\.teamEngine) private var engine
    @State private var model: VideoAnalysisModel?

    var body: some View {
        Group {
            if let model {
                VideoAnalysisContent(model: model)
            } else {
                Theme.Palette.background.ignoresSafeArea()
            }
        }
        .navigationTitle("Analyst")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if model == nil {
                model = VideoAnalysisModel(video: video, all: all, api: api, engine: engine)
            }
        }
    }
}

private struct VideoAnalysisContent: View {
    @Bindable var model: VideoAnalysisModel
    @State private var editing: AnalystLesson?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.lg) {
                VStack(alignment: .leading, spacing: Theme.Space.xs) {
                    Text(model.video.title)
                        .font(Theme.Font.h1)
                        .foregroundStyle(Theme.Palette.text)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Published \(model.video.publishedAt.formatted(date: .abbreviated, time: .omitted))")
                        .font(Theme.Font.caption)
                        .foregroundStyle(Theme.Palette.textMuted)
                }
                YouTubeCountsCard(model: model)
                ComparisonCard(model: model)
                LessonsSection(model: model, onEdit: { editing = $0 })
            }
            .padding(Theme.Space.base)
        }
        .background(Theme.Palette.background)
        .sheet(item: $editing) { lesson in
            ProposalEditorSheet(
                navigationTitle: "Edit Lesson",
                footer: "Saving keeps it in Channel Memory under Lessons, where the team can read it.",
                text: model.memoryText(for: lesson),
                acceptTitle: "Save",
                lines: 3...10
            ) { try await model.save(lesson, editedText: $0) }
        }
        .alert("Couldn't save", isPresented: isShowingError, presenting: model.errorMessage) { _ in
            Button("OK", role: .cancel) {}
        } message: { Text($0) }
    }

    private var isShowingError: Binding<Bool> {
        Binding(get: { model.errorMessage != nil }, set: { if !$0 { model.errorMessage = nil } })
    }
}

// MARK: - YouTube's numbers

private struct YouTubeCountsCard: View {
    let model: VideoAnalysisModel

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            Eyebrow(text: "YouTube's numbers")
            if let latest = model.video.latest {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: Theme.Space.lg) { tiles(latest) }
                    VStack(alignment: .leading, spacing: Theme.Space.md) { tiles(latest) }
                }
                Text("As of \(latest.capturedAt.formatted(date: .abbreviated, time: .shortened)), straight from YouTube. Nothing added or adjusted.")
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
                if model.history.count >= 2 {
                    CapturesChart(captures: model.history)
                    Text("Views at each of the \(model.history.count) captures, placed on the dates they were taken. Only real captures are drawn.")
                        .font(Theme.Font.muted)
                        .foregroundStyle(Theme.Palette.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else {
                Text("No captures yet. YouTube's counts show here after the first one.")
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Palette.textMuted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }

    @ViewBuilder
    private func tiles(_ capture: VideoCapture) -> some View {
        ForEach(VideoMetric.allCases, id: \.self) { metric in
            CountTile(label: metric.label, value: metric.value(in: capture))
        }
    }
}

/// YouTube's view counts on the dates they were captured. A dot marks
/// each real capture; the line between them only joins those dots.
private struct CapturesChart: View {
    let captures: [VideoCapture]

    var body: some View {
        Chart(captures, id: \.capturedAt) { capture in
            LineMark(x: .value("Captured", capture.capturedAt), y: .value("Views", capture.viewCount))
                .foregroundStyle(Theme.Palette.teal)
                .lineStyle(StrokeStyle(lineWidth: Theme.Size.sparklineStroke, lineCap: .round))
            PointMark(x: .value("Captured", capture.capturedAt), y: .value("Views", capture.viewCount))
                .foregroundStyle(Theme.Palette.teal)
                .symbolSize(Theme.Size.captureDot)
        }
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 3)) {
                AxisValueLabel(format: .dateTime.month(.abbreviated).day())
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) {
                AxisGridLine().foregroundStyle(Theme.Palette.border)
                AxisValueLabel()
            }
        }
        .frame(height: Theme.Size.captureChartHeight)
        .accessibilityElement()
        .accessibilityLabel(summary)
    }

    private var summary: String {
        guard let first = captures.first, let last = captures.last else { return "No captures." }
        let date = { (d: Date) in d.formatted(date: .abbreviated, time: .omitted) }
        return "Views at \(captures.count) captures, from \(first.viewCount.formatted()) on \(date(first.capturedAt)) to \(last.viewCount.formatted()) on \(date(last.capturedAt))."
    }
}

private struct CountTile: View {
    let label: String
    /// Nil when YouTube hides it (likes or comments turned off).
    let value: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            Text(value?.formatted() ?? "Hidden")
                .font(value == nil ? Theme.Font.body : Theme.Font.metricSmall)
                .foregroundStyle(value == nil ? Theme.Palette.textMuted : Theme.Palette.text)
            Text(label)
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.textMuted)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Comparison

private struct ComparisonCard: View {
    let model: VideoAnalysisModel

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            Eyebrow(text: "First \(VideoComparison.windowDays) days, versus your earlier videos")
            if let ready = model.comparisonDate, ready > .now {
                note("This video isn't \(VideoComparison.windowDays) days old yet. The comparison appears after \(ready.formatted(date: .abbreviated, time: .omitted)).")
            } else if model.comparisons.isEmpty {
                note("There's no capture from this video's day \(VideoComparison.windowDays), so there's nothing fair to compare.")
            } else {
                InsightBadge(kind: .fact, confidence: .high)
                ForEach(model.comparisons, id: \.metric) { ComparisonRow(comparison: $0) }
                note("Each video's count on day \(VideoComparison.windowDays), averaged over up to your last \(VideoComparison.previousCount). Simple math on YouTube's numbers; not a score.")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(Theme.Font.caption)
            .foregroundStyle(Theme.Palette.textMuted)
            .fixedSize(horizontal: false, vertical: true)
    }
}

private struct ComparisonRow: View {
    let comparison: MetricComparison

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            Text("\(comparison.metric.label): \(comparison.value.formatted())")
                .font(Theme.Font.h3)
                .foregroundStyle(Theme.Palette.text)
            if let average = comparison.average, let difference = comparison.differenceText {
                Text("Your average of the last \(comparison.comparedCount): \(average.formatted())")
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Palette.textMuted)
                Text(difference)
                    .font(Theme.Font.body)
                    .foregroundStyle((comparison.difference ?? 0) > 0 ? Theme.Palette.teal : Theme.Palette.textMuted)
            } else {
                Text("Only \(comparison.comparedCount) earlier \(comparison.comparedCount == 1 ? "video has" : "videos have") this number at day \(VideoComparison.windowDays); an average needs \(VideoComparison.minimumCompared).")
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Lessons

private struct LessonsSection: View {
    let model: VideoAnalysisModel
    let onEdit: (AnalystLesson) -> Void

    private var visible: [AnalystLesson] {
        model.lessons.filter { model.state(of: $0) != .dismissed }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            AdaptiveHStack(spacing: Theme.Space.sm) {
                TeammateGlyph(teammate: .analyst)
                Eyebrow(text: "Lessons from the Analyst")
            }
            if !model.availability.isReady {
                TeamUnavailableView(availability: model.availability)
            } else {
                if let streaming = model.streaming {
                    TeammatePresence(teammate: .analyst, activity: "reading the numbers")
                    if !streaming.isEmpty { StreamingText(text: streaming) }
                }
                ForEach(visible) { lesson in
                    LessonCard(
                        lesson: lesson,
                        state: model.state(of: lesson),
                        isSample: model.usesSampleAnswers,
                        onSave: { save(lesson) },
                        onEdit: { onEdit(lesson) },
                        onDismiss: { model.dismiss(lesson) }
                    )
                }
                if let failure = model.failure {
                    Label(failure, systemImage: "exclamationmark.triangle")
                        .font(Theme.Font.caption)
                        .foregroundStyle(Theme.Palette.textMuted)
                }
                if !model.canWriteLessons {
                    Text("Lessons come once this video has a \(VideoComparison.windowDays)-day comparison to learn from.")
                        .font(Theme.Font.caption)
                        .foregroundStyle(Theme.Palette.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                } else if !model.isWriting {
                    Text("Written from the numbers above only. Keep the ones that ring true; they go to Channel Memory, where the team reads them.")
                        .font(Theme.Font.caption)
                        .foregroundStyle(Theme.Palette.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                    Button(model.lessons.isEmpty ? "Ask the Analyst for Lessons" : "New Lessons",
                           systemImage: Teammate.analyst.systemImage,
                           action: model.askForLessons)
                        .buttonStyle(SecondaryButtonStyle())
                }
            }
        }
    }

    private func save(_ lesson: AnalystLesson) {
        Task {
            do {
                try await model.save(lesson)
            } catch {
                model.errorMessage = ChannelMemoryModel.message(for: error)
            }
        }
    }
}

private struct LessonCard: View {
    let lesson: AnalystLesson
    let state: VideoAnalysisModel.LessonState
    let isSample: Bool
    let onSave: () -> Void
    let onEdit: () -> Void
    let onDismiss: () -> Void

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
            if state == .saved {
                Label("Saved to Channel Memory", systemImage: "checkmark.circle")
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.teal)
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
            .buttonStyle(PrimaryButtonStyle())
        Button("Edit", action: onEdit)
            .buttonStyle(SecondaryButtonStyle())
        Button("Dismiss", action: onDismiss)
            .font(Theme.Font.h3)
            .foregroundStyle(Theme.Palette.textMuted)
            .frame(minWidth: Theme.Size.minTapTarget, minHeight: Theme.Size.minTapTarget)
            .padding(.horizontal, Theme.Space.sm)
    }
}

#Preview("Video analysis") {
    NavigationStack {
        VideoAnalysisView(video: SampleData.publishedVideos[1], all: SampleData.publishedVideos)
    }
    .environment(\.creatorAPI, MockCreatorAPI(latency: .zero))
    .environment(\.teamEngine, MockTeamEngine(wordDelay: .zero))
    .preferredColorScheme(.dark)
}

#Preview("Too new, no engine") {
    NavigationStack {
        VideoAnalysisView(video: SampleData.publishedVideos[0], all: SampleData.publishedVideos)
    }
    .environment(\.creatorAPI, MockCreatorAPI(latency: .zero))
    .environment(\.teamEngine, UnavailableTeamEngine(availability: .appleIntelligenceOff))
    .preferredColorScheme(.dark)
}
