//
//  AnalystTask.swift
//  CreatorOS
//
//  The Analyst's world. Code reads YouTube's own counts for a published
//  video and compares them with the creator's earlier videos using simple
//  math only: a count at the same age, an average, a difference. No scores,
//  no ratings, no made-up metrics (YouTube's derived-metrics policy). The
//  model then writes one to three lessons from those lines, and code checks
//  every one before it's shown.
//
//  No FoundationModels dependency: the mock engine uses this too.
//

import Foundation

// MARK: - Simple math on YouTube's counts

nonisolated enum VideoMetric: String, CaseIterable, Hashable, Sendable {
    case views, likes, comments

    var label: String { rawValue.capitalized }

    func value(in capture: VideoCapture) -> Int? {
        switch self {
        case .views: capture.viewCount
        case .likes: capture.likeCount
        case .comments: capture.commentCount
        }
    }
}

/// One metric for one video at the same age as its earlier videos:
/// "Views in the first 7 days: 1,240. Your average of the last 8: 960."
nonisolated struct MetricComparison: Hashable, Sendable {
    let metric: VideoMetric
    let value: Int
    /// Nil when fewer than `VideoComparison.minimumCompared` earlier videos
    /// have the same number at the same age.
    let average: Int?
    /// How many earlier videos the average uses.
    let comparedCount: Int

    var difference: Int? { average.map { value - $0 } }

    /// "280 more than your average", "40 fewer", "the same as".
    var differenceText: String? {
        guard let difference else { return nil }
        if difference == 0 { return "The same as your average" }
        let amount = abs(difference).formatted()
        return difference > 0 ? "\(amount) more than your average" : "\(amount) fewer than your average"
    }
}

nonisolated enum VideoComparison {

    /// The age the comparison uses.
    static let windowDays = 7
    /// A capture counts as the day-7 number if it's taken between day 7 and
    /// day 8. Anything later would flatter or penalize the video.
    static let windowSlackHours = 24
    /// Compared with up to this many earlier videos.
    static let previousCount = 10
    /// An average of fewer videos than this isn't worth showing.
    static let minimumCompared = 3

    /// YouTube's counts from the capture taken on day `windowDays`, if the
    /// server took one in time.
    static func capture(atWindowOf video: PublishedVideo, calendar: Calendar = .current) -> VideoCapture? {
        guard let start = calendar.date(byAdding: .day, value: windowDays, to: video.publishedAt),
              let end = calendar.date(byAdding: .hour, value: windowSlackHours, to: start) else { return nil }
        return video.captures
            .filter { $0.capturedAt >= start && $0.capturedAt < end }
            .min { $0.capturedAt < $1.capturedAt }
    }

    /// The earlier videos it's compared with: published before it, newest
    /// first, at most `previousCount`.
    static func previous(to video: PublishedVideo, in all: [PublishedVideo]) -> [PublishedVideo] {
        Array(all
            .filter { $0.publishedAt < video.publishedAt }
            .sorted { $0.publishedAt > $1.publishedAt }
            .prefix(previousCount))
    }

    /// One comparison per metric the video has a day-7 number for. Empty
    /// when the video is younger than the window or wasn't captured in time.
    static func comparisons(for video: PublishedVideo, among all: [PublishedVideo]) -> [MetricComparison] {
        guard let mine = capture(atWindowOf: video) else { return [] }
        let earlier = previous(to: video, in: all).compactMap { capture(atWindowOf: $0) }
        return VideoMetric.allCases.compactMap { metric in
            guard let value = metric.value(in: mine) else { return nil }
            let values = earlier.compactMap(metric.value(in:))
            let average = values.count >= minimumCompared
                ? Int((Double(values.reduce(0, +)) / Double(values.count)).rounded())
                : nil
            return MetricComparison(metric: metric, value: value, average: average, comparedCount: values.count)
        }
    }

    /// When the 7-day numbers will exist, for a video that's too new.
    static func windowDate(for video: PublishedVideo, calendar: Calendar = .current) -> Date? {
        calendar.date(byAdding: .day, value: windowDays, to: video.publishedAt)
    }
}

// MARK: - Lessons

nonisolated struct AnalystContext: Hashable, Sendable {
    var video: PublishedVideo
    var comparisons: [MetricComparison]
    /// Earlier videos with their day-7 views, for patterns across videos.
    var earlier: [EarlierVideo]
    /// Lessons already in Channel Memory, so the Analyst doesn't repeat them.
    var savedLessons: [String]

    struct EarlierVideo: Hashable, Sendable {
        let title: String
        let views: Int
    }

    /// Built from data by code.
    static func make(
        for video: PublishedVideo, among all: [PublishedVideo], memory: [ChannelMemoryEntry]
    ) -> AnalystContext {
        let earlier = VideoComparison.previous(to: video, in: all).compactMap { other in
            VideoComparison.capture(atWindowOf: other).map { EarlierVideo(title: other.title, views: $0.viewCount) }
        }
        return AnalystContext(
            video: video,
            comparisons: VideoComparison.comparisons(for: video, among: all),
            earlier: earlier,
            savedLessons: memory.filter { $0.category == .lesson }.map(\.text)
        )
    }

    /// How many videos the averages actually rest on.
    var comparedCount: Int { comparisons.map(\.comparedCount).max() ?? 0 }
}

nonisolated struct AnalystRequest: Hashable, Sendable {
    var context: AnalystContext
}

/// One lesson, labeled by code.
nonisolated struct AnalystLesson: Identifiable, Hashable, Sendable {
    let id: UUID
    let kind: InsightKind
    let confidence: InsightConfidence
    let evidence: [String]
    let text: String

    init(id: UUID = UUID(), kind: InsightKind, confidence: InsightConfidence, evidence: [String], text: String) {
        self.id = id
        self.kind = kind
        self.confidence = confidence
        self.evidence = evidence
        self.text = text
    }

    /// What goes into Channel Memory. A hypothesis keeps saying so there,
    /// so no teammate later reads it as settled.
    var memoryText: String {
        kind == .hypothesis ? "\(text) (A hypothesis, not proven.)" : text
    }
}

nonisolated enum LessonEvent: Hashable, Sendable {
    /// The lesson being written, so far.
    case partial(String)
    /// One finished, checked lesson. Arrives one to three times.
    case completed(AnalystLesson)
}

nonisolated enum AnalystPrompt {

    static let levels = 0..<3
    static let maxLessons = 3

    static let instructions = """
        You are the Analyst on a YouTube creator's team in CreatorOS. You are an AI teammate, not a person. \
        You turn the numbers you're given into short lessons for the next video.

        Rules:
        - Write one to three lessons, each one or two sentences, in plain words.
        - Use only the numbers in the prompt, copied exactly. Never calculate, estimate or invent a number.
        - Never give a score, grade or rating. Never mention click-through rate, impressions, retention, \
        watch time or revenue: you don't have them.
        - One video can't prove why something happened. Say "might" for causes.
        - Don't repeat a saved lesson.
        - In evidence, quote the exact prompt lines each lesson relies on.
        - kind: fact only when the lesson restates a line; pattern only for something seen across several videos; \
        recommendation for what to try next; hypothesis for a guess about why. \
        confidence: high only when the lines directly show it; exploratory when unsure.
        """

    static func build(_ request: AnalystRequest, level: Int) -> TeamPrompt {
        let context = request.context
        let video = context.video
        let date = { (d: Date) in d.formatted(date: .abbreviated, time: .omitted) }
        var lines = ["Video: \(video.title). Published \(date(video.publishedAt))."]
        if let latest = video.latest {
            lines.append("YouTube's counts as of \(date(latest.capturedAt)): \(counts(in: latest)).")
        }
        for comparison in context.comparisons {
            lines.append(AnalystText.line(for: comparison))
        }
        let earlierLimit = [6, 3, 0][min(level, 2)]
        for other in context.earlier.prefix(earlierLimit) {
            lines.append("Earlier video: \(other.title). Views in the first \(VideoComparison.windowDays) days: \(other.views.formatted()).")
        }
        let lessonLimit = [3, 2, 1][min(level, 2)]
        for lesson in context.savedLessons.prefix(lessonLimit) {
            lines.append("Saved lesson: \(lesson.prefix(160))")
        }
        let text = lines.joined(separator: "\n")
        return TeamPrompt(context: text, prompt: "\(text)\n\nJob: Write one to three lessons for the next video.")
    }

    static func counts(in capture: VideoCapture) -> String {
        var parts = ["\(capture.viewCount.formatted()) views"]
        if let likes = capture.likeCount { parts.append("\(likes.formatted()) likes") }
        if let comments = capture.commentCount { parts.append("\(comments.formatted()) comments") }
        return parts.formatted(.list(type: .and))
    }
}

nonisolated enum AnalystText {
    /// "Views in the first 7 days: 1,240. Average of your last 8 videos: 960. 280 more than your average."
    static func line(for comparison: MetricComparison) -> String {
        var line = "\(comparison.metric.label) in the first \(VideoComparison.windowDays) days: \(comparison.value.formatted())."
        if let average = comparison.average, let difference = comparison.differenceText {
            line += " Average of your last \(comparison.comparedCount) videos: \(average.formatted()). \(difference)."
        }
        return line
    }
}

/// Code's checks on every lesson, whichever engine wrote it.
nonisolated enum AnalystHonesty {

    /// Metrics the Analyst never sees. A lesson that mentions one made it up.
    private static let unavailable = [
        "click-through", "click through", "ctr", "impression", "retention", "watch time", "watch-time",
        "average view duration", "revenue", "rpm", "cpm", "subscribers gained",
    ]
    /// Words that turn counts into a made-up score.
    private static let scoring = ["score", "rating", "grade", "/10", "out of 10", "out of 100"]

    /// The lesson as shown, or nil when it can't be shown honestly.
    static func lesson(
        text: String,
        kind: InsightKind,
        confidence: InsightConfidence,
        evidence: [String],
        context: AnalystContext,
        prompt: TeamPrompt
    ) -> AnalystLesson? {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let lowered = " \(text.lowercased()) "
        guard !text.isEmpty else { return nil }
        if unavailable.contains(where: { lowered.contains($0) }) { return nil }
        if scoring.contains(where: { lowered.contains($0) }) { return nil }

        var label = TeamHonesty.label(
            kind: kind, confidence: confidence, evidence: evidence,
            body: text, sourceText: prompt.context
        )
        // A pattern needs several videos behind it.
        if label.kind == .pattern && context.comparedCount < VideoComparison.minimumCompared {
            label = (.hypothesis, .exploratory, label.evidence)
        }
        return AnalystLesson(kind: label.kind, confidence: label.confidence, evidence: label.evidence, text: text)
    }

    /// Drops repeats (of each other or of saved lessons) and keeps at most
    /// three.
    static func distinct(_ lessons: [AnalystLesson], saved: [String]) -> [AnalystLesson] {
        var seen = Set(saved.map(TeamHonesty.normalized))
        var kept: [AnalystLesson] = []
        for lesson in lessons where kept.count < AnalystPrompt.maxLessons {
            let key = TeamHonesty.normalized(lesson.text)
            guard seen.insert(key).inserted else { continue }
            kept.append(lesson)
        }
        return kept
    }
}
