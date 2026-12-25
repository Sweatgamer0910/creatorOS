//
//  AskAboutThis.swift
//  CreatorOS
//
//  "Ask about this" (Labs), the rules. Code decides which questions the
//  numbers can answer, routes a typed question to one of them (plain
//  keyword rules, no model), gathers the evidence lines, picks the label
//  and the one next step, and writes its own plain answer. The on-device
//  model may only reword that answer (AskTask), and code checks it.
//
//  Only YouTube's public counts are here: a video's views, likes and
//  comments over time, its first 7 days next to the creator's own recent
//  videos, and the channel's daily captures (30 days at most). No scores,
//  no predictions, no other channels, and never a cause stated as fact.
//
//  Pure and tested. No FoundationModels dependency.
//

import Foundation

// MARK: - What's being asked about

nonisolated enum AskSubject: Hashable, Sendable {
    /// One published video, and the creator's others for the comparison.
    case video(PublishedVideo, all: [PublishedVideo])
    /// The channel's daily captures and the videos published in them.
    case channel(history: [ChannelSnapshot], videos: [PublishedVideo])

    /// Questions are kept per video, and once for the channel.
    var historyKey: String {
        switch self {
        case .video(let video, _): "video.\(video.id)"
        case .channel: "channel"
        }
    }

    /// How a saved answer names it in Channel Memory.
    var memoryName: String {
        switch self {
        case .video(let video, _): "\"\(video.title)\""
        case .channel: "your channel"
        }
    }

    var isVideo: Bool {
        if case .video = self { return true }
        return false
    }
}

// MARK: - Questions code can answer

nonisolated enum AskQuestion: String, Codable, CaseIterable, Sendable {
    // A video
    case firstWeek, engagement, videoGrowth, videoBestDay, videoLatest
    // The channel
    case viewsChange, aroundPublish, subscribersChange, channelBestDay

    /// As a suggestion, in the creator's words.
    var text: String {
        switch self {
        case .firstWeek: "How did its first week compare with my recent videos?"
        case .engagement: "How do its likes and comments compare with my average?"
        case .videoGrowth: "How have its views grown since it was published?"
        case .videoBestDay: "Which day did it gain the most views?"
        case .videoLatest: "What are its latest numbers?"
        case .viewsChange: "How much have my views changed lately?"
        case .aroundPublish: "What did views do around my last upload?"
        case .subscribersChange: "How have my subscribers changed?"
        case .channelBestDay: "Which day did my channel gain the most views?"
        }
    }

    /// Suggestion order: the most useful comparison first.
    static let videoQuestions: [AskQuestion] = [.firstWeek, .engagement, .videoGrowth, .videoBestDay, .videoLatest]
    static let channelQuestions: [AskQuestion] = [.viewsChange, .aroundPublish, .subscribersChange, .channelBestDay]
}

/// The one thing to do after an answer. It always does something in the app.
nonisolated enum AskNextStep: Codable, Hashable, Sendable {
    case startIdea
    case openVideo(id: PublishedVideo.ID, title: String)

    var title: String {
        switch self {
        case .startIdea: "Start an Idea"
        case .openVideo(_, let title): "Open \"\(title)\""
        }
    }

    var systemImage: String {
        switch self {
        case .startIdea: "lightbulb"
        case .openVideo: "play.rectangle"
        }
    }
}

/// When the numbers can't answer: why, and what would.
nonisolated struct AskLimit: Codable, Hashable, Sendable {
    let reason: String
    let wouldAnswer: String
}

/// Everything code found for one question. The model only rewords
/// `sentence`; the label, evidence and next step stay code's.
nonisolated struct AskFacts: Hashable, Sendable {
    let question: AskQuestion
    /// Exact lines from YouTube's counts. The card's "why".
    let evidence: [String]
    /// Code's own plain answer, built from the evidence only.
    let sentence: String
    let kind: InsightKind
    let confidence: InsightConfidence
    let nextStep: AskNextStep
    /// True when several of the creator's videos stand behind it.
    let supportsPattern: Bool
    /// The creator asked why. The numbers show what, never why.
    var asksWhy = false

    /// The sentence as shown when code words it.
    var plainAnswer: String {
        asksWhy ? "\(sentence) The numbers show what happened, not why." : sentence
    }
}

nonisolated enum AskResolution: Hashable, Sendable {
    case facts(AskFacts)
    case limit(AskLimit)
}

// MARK: - The rules

nonisolated enum AskRules {

    static let suggestionCount = 3

    /// Up to three questions this data can answer right now, in order.
    static func suggestions(for subject: AskSubject, now: Date = .now) -> [AskQuestion] {
        let candidates = subject.isVideo ? AskQuestion.videoQuestions : AskQuestion.channelQuestions
        return Array(candidates.filter {
            if case .facts = resolve($0, subject: subject, now: now) { return true }
            return false
        }.prefix(suggestionCount))
    }

    /// The facts for a question, or why there aren't any.
    static func resolve(_ question: AskQuestion, subject: AskSubject, now: Date = .now) -> AskResolution {
        switch (subject, question) {
        case (.video(let video, let all), .firstWeek): firstWeek(video, all: all, now: now)
        case (.video(let video, let all), .engagement): engagement(video, all: all, now: now)
        case (.video(let video, _), .videoGrowth): videoGrowth(video)
        case (.video(let video, _), .videoBestDay): videoBestDay(video)
        case (.video(let video, _), .videoLatest): videoLatest(video)
        case (.channel(let history, _), .viewsChange): change(history, metric: .views)
        case (.channel(let history, _), .subscribersChange): change(history, metric: .subscribers)
        case (.channel(let history, _), .channelBestDay): channelBestDay(history)
        case (.channel(let history, let videos), .aroundPublish): aroundPublish(history, videos: videos)
        case (.video, _):
            .limit(AskLimit(
                reason: "That's a question about your whole channel.",
                wouldAnswer: "Your Channel, from Home or Growth, answers it from the channel's daily numbers."
            ))
        case (.channel, _):
            .limit(AskLimit(
                reason: "That's a question about one video.",
                wouldAnswer: "Open the video from the chart and ask there."
            ))
        }
    }

    // MARK: A video

    private static func firstWeek(_ video: PublishedVideo, all: [PublishedVideo], now: Date) -> AskResolution {
        let comparisons = VideoComparison.comparisons(for: video, among: all)
        guard let views = comparisons.first(where: { $0.metric == .views }) else {
            return .limit(noFirstWeek(video, now: now))
        }
        guard let average = views.average else { return .limit(tooFewEarlier(views.comparedCount)) }
        let sentence = "In its first \(VideoComparison.windowDays) days it got \(views.value.formatted()) views, "
            + comparedPhrase(views, average: average, noun: "the \(average.formatted()) average of your last \(views.comparedCount) videos")
            + "."
        return .facts(AskFacts(
            question: .firstWeek, evidence: [AnalystText.line(for: views)], sentence: sentence,
            kind: .fact, confidence: .high, nextStep: .startIdea,
            supportsPattern: views.comparedCount >= VideoComparison.minimumCompared
        ))
    }

    private static func engagement(_ video: PublishedVideo, all: [PublishedVideo], now: Date) -> AskResolution {
        if let latest = video.latest, latest.likeCount == nil, latest.commentCount == nil {
            return .limit(AskLimit(
                reason: "YouTube isn't showing likes or comments for this video, so there's nothing to compare.",
                wouldAnswer: "They'd count again if likes and comments are visible on the video in YouTube Studio."
            ))
        }
        let comparisons = VideoComparison.comparisons(for: video, among: all)
        guard !comparisons.isEmpty else { return .limit(noFirstWeek(video, now: now)) }
        let compared = comparisons.filter { $0.metric != .views && $0.average != nil }
        guard !compared.isEmpty else {
            let most = comparisons.filter { $0.metric != .views }.map(\.comparedCount).max() ?? 0
            return .limit(tooFewEarlier(most))
        }
        let parts = compared.compactMap { comparison -> String? in
            guard let average = comparison.average else { return nil }
            let noun = "your average of \(average.formatted())"
            return "\(comparison.value.formatted()) \(comparison.metric.label.lowercased()), "
                + comparedPhrase(comparison, average: average, noun: noun)
        }
        let sentence = "In its first \(VideoComparison.windowDays) days it got \(parts.joined(separator: ", and ")))."
        return .facts(AskFacts(
            question: .engagement, evidence: compared.map(AnalystText.line(for:)), sentence: sentence,
            kind: .fact, confidence: .high, nextStep: .startIdea,
            supportsPattern: compared.allSatisfy { $0.comparedCount >= VideoComparison.minimumCompared }
        ))
    }

    private static func videoGrowth(_ video: PublishedVideo) -> AskResolution {
        let captures = video.captures.sorted { $0.capturedAt < $1.capturedAt }
        guard let first = captures.first, let last = captures.last, captures.count >= 2 else {
            return .limit(AskLimit(
                reason: "YouTube has counted this video once so far, so there's no growth to read yet.",
                wouldAnswer: "A second capture would. They usually arrive daily."
            ))
        }
        let sentence = "Views went from \(first.viewCount.formatted()) on \(day(first.capturedAt)) "
            + "to \(last.viewCount.formatted()) on \(day(last.capturedAt))"
            + changePhrase(last.viewCount - first.viewCount) + "."
        return .facts(AskFacts(
            question: .videoGrowth,
            evidence: [
                captureLine(first.capturedAt, first.viewCount, "views"),
                captureLine(last.capturedAt, last.viewCount, "views"),
                differenceLine(last.viewCount - first.viewCount, "views"),
            ],
            sentence: sentence, kind: .fact, confidence: .high, nextStep: .startIdea, supportsPattern: false
        ))
    }

    private static func videoBestDay(_ video: PublishedVideo) -> AskResolution {
        bestDay(
            video.captures.map { (date: $0.capturedAt, value: $0.viewCount) },
            question: .videoBestDay, subject: "Its", nextStep: .startIdea
        )
    }

    private static func videoLatest(_ video: PublishedVideo) -> AskResolution {
        guard let latest = video.latest else {
            return .limit(AskLimit(
                reason: "YouTube hasn't reported this video yet.",
                wouldAnswer: "The first capture would. It usually arrives within a day of publishing."
            ))
        }
        let counts = AnalystPrompt.counts(in: latest)
        return .facts(AskFacts(
            question: .videoLatest,
            evidence: ["YouTube's counts as of \(day(latest.capturedAt)): \(counts)."],
            sentence: "As of \(day(latest.capturedAt)), it has \(counts).",
            kind: .fact, confidence: .high, nextStep: .startIdea, supportsPattern: false
        ))
    }

    // MARK: The channel

    private static func change(_ history: [ChannelSnapshot], metric: ChannelSeries.Metric) -> AskResolution {
        guard !history.isEmpty else { return .limit(noChannelYet) }
        let range = ChannelSeries.availableRanges(history).last ?? .week
        let points = ChannelSeries.points(history, metric: metric, range: range)
        guard let first = points.first, let last = points.last, points.count >= 2,
              let sentence = ChannelSeries.sentence(points, metric: metric) else {
            return .limit(oneChannelCapture)
        }
        let noun = metric.label.lowercased()
        return .facts(AskFacts(
            question: metric == .subscribers ? .subscribersChange : .viewsChange,
            evidence: [
                captureLine(first.date, first.value, noun),
                captureLine(last.date, last.value, noun),
                differenceLine(last.value - first.value, noun),
            ],
            sentence: sentence, kind: .fact, confidence: .high, nextStep: .startIdea, supportsPattern: false
        ))
    }

    private static func channelBestDay(_ history: [ChannelSnapshot]) -> AskResolution {
        guard !history.isEmpty else { return .limit(noChannelYet) }
        return bestDay(
            history.map { (date: $0.capturedAt, value: $0.viewCount) },
            question: .channelBestDay, subject: "Your channel's", nextStep: .startIdea
        )
    }

    /// The channel's views from the capture before the last upload's day to
    /// the first capture from the day after. When, never why.
    private static func aroundPublish(_ history: [ChannelSnapshot], videos: [PublishedVideo], calendar: Calendar = .current) -> AskResolution {
        guard !history.isEmpty else { return .limit(noChannelYet) }
        let range = ChannelSeries.availableRanges(history).last ?? .week
        guard let window = ChannelSeries.window(history, range: range),
              let publishDay = ChannelSeries.publishDays(videos, in: window).last,
              let video = publishDay.videos.last else {
            return .limit(AskLimit(
                reason: "No video was published in the days YouTube has captured for your channel.",
                wouldAnswer: "Your next upload would. Its day shows on the chart, with captures either side."
            ))
        }
        let sorted = history.sorted { $0.capturedAt < $1.capturedAt }
        guard let nextDay = calendar.date(byAdding: .day, value: 1, to: publishDay.day),
              let before = sorted.last(where: { $0.capturedAt < publishDay.day }),
              let after = sorted.first(where: { $0.capturedAt >= nextDay }) else {
            return .limit(AskLimit(
                reason: "There isn't a capture from both before and after \"\(video.title)\" went up.",
                wouldAnswer: "A capture the day before an upload and one the day after would."
            ))
        }
        let sentence = "Channel views went from \(before.viewCount.formatted()) on \(day(before.capturedAt)) "
            + "to \(after.viewCount.formatted()) on \(day(after.capturedAt)), around when you published \"\(video.title)\""
            + changePhrase(after.viewCount - before.viewCount) + "."
        return .facts(AskFacts(
            question: .aroundPublish,
            evidence: [
                "Published \(day(video.publishedAt)): \"\(video.title)\".",
                captureLine(before.capturedAt, before.viewCount, "views"),
                captureLine(after.capturedAt, after.viewCount, "views"),
                differenceLine(after.viewCount - before.viewCount, "views"),
            ],
            sentence: sentence, kind: .fact, confidence: .high,
            nextStep: .openVideo(id: video.id, title: video.title), supportsPattern: false
        ))
    }

    // MARK: Shared

    /// The biggest rise between two captures one calendar day apart.
    private static func bestDay(
        _ values: [(date: Date, value: Int)], question: AskQuestion, subject: String, nextStep: AskNextStep
    ) -> AskResolution {
        let sorted = values.sorted { $0.date < $1.date }
        let pairs = zip(sorted, sorted.dropFirst()).filter {
            ChannelSeries.dayCount(from: $0.0.date, to: $0.1.date) == 1
        }
        guard let best = pairs.max(by: { ($0.1.value - $0.0.value) < ($1.1.value - $1.0.value) }) else {
            return .limit(AskLimit(
                reason: "There aren't two captures a day apart to compare.",
                wouldAnswer: "Captures on back-to-back days would. They build up as YouTube is read each day."
            ))
        }
        let gain = best.1.value - best.0.value
        let sentence = gain > 0
            ? "\(subject) biggest one-day gain was \(gain.formatted()) views, from \(day(best.0.date)) to \(day(best.1.date))."
            : "Views didn't rise between any two captures a day apart."
        return .facts(AskFacts(
            question: question,
            evidence: [
                captureLine(best.0.date, best.0.value, "views"),
                captureLine(best.1.date, best.1.value, "views"),
                differenceLine(gain, "views"),
            ],
            sentence: sentence, kind: .fact, confidence: .high, nextStep: nextStep, supportsPattern: false
        ))
    }

    private static func noFirstWeek(_ video: PublishedVideo, now: Date) -> AskLimit {
        if let ready = VideoComparison.windowDate(for: video), ready > now {
            return AskLimit(
                reason: "It's too soon: its first \(VideoComparison.windowDays) days end on \(day(ready)).",
                wouldAnswer: "Ask again after \(day(ready)), once YouTube's day-\(VideoComparison.windowDays) numbers are in."
            )
        }
        return AskLimit(
            reason: "There's no capture from its seventh day, so there's no fair first-week number.",
            wouldAnswer: "A capture on day \(VideoComparison.windowDays) would. Later videos get one when YouTube is read that day."
        )
    }

    private static func tooFewEarlier(_ count: Int) -> AskLimit {
        AskLimit(
            reason: "Only \(count) of your earlier videos have a first-week number, and an average needs \(VideoComparison.minimumCompared).",
            wouldAnswer: "More published videos would. Each one counts once it's \(VideoComparison.windowDays) days old."
        )
    }

    private static let noChannelYet = AskLimit(
        reason: "YouTube hasn't reported your channel yet.",
        wouldAnswer: "Connecting a channel on creatoros.onl would. The first numbers usually arrive within a day."
    )

    private static let oneChannelCapture = AskLimit(
        reason: "YouTube has reported your channel once so far, so there's no change to read.",
        wouldAnswer: "A second day's capture would. It usually arrives within a day."
    )

    /// ", 200 more than X", ", 40 fewer than X", ", the same as X".
    private static func comparedPhrase(_ comparison: MetricComparison, average: Int, noun: String) -> String {
        let difference = comparison.value - average
        if difference == 0 { return "the same as \(noun)" }
        let amount = abs(difference).formatted()
        return difference > 0 ? "\(amount) more than \(noun)" : "\(amount) fewer than \(noun)"
    }

    private static func changePhrase(_ change: Int) -> String {
        if change > 0 { return ", up \(change.formatted())" }
        if change < 0 { return ", down \((-change).formatted())" }
        return ", no change"
    }

    static func captureLine(_ date: Date, _ value: Int, _ noun: String) -> String {
        "Captured \(day(date)): \(value.formatted()) \(noun)."
    }

    /// Code's subtraction, shown with the captures it came from.
    static func differenceLine(_ change: Int, _ noun: String) -> String {
        if change > 0 { return "Difference: \(change.formatted()) more \(noun)." }
        if change < 0 { return "Difference: \((-change).formatted()) fewer \(noun)." }
        return "Difference: no change in \(noun)."
    }

    static func day(_ date: Date) -> String {
        date.formatted(.dateTime.month(.abbreviated).day())
    }
}

// MARK: - Routing a typed question

/// Where a typed question goes: to a question code can answer, or to a
/// plain "these numbers can't answer that" with what would.
nonisolated enum AskRoute: Hashable, Sendable {
    case question(AskQuestion, asksWhy: Bool)
    case limit(AskLimit)
}

nonisolated enum AskRouter {

    /// Things YouTube's public counts don't include, and how to name them.
    static let missingMetrics: [(keywords: [String], name: String)] = [
        (["click-through", "click through", "ctr", "impression"], "click-through rate or impressions"),
        (["retention", "watch time", "watch-time", "view duration", "drop off", "drop-off", "how long people"], "watch time or retention"),
        (["revenue", "money", " earn", " rpm", " cpm", " paid", "income"], "revenue"),
        (["traffic", "search term", "suggested", "browse feature", "where viewers came"], "traffic sources"),
        (["demographic", " age ", " ages", "gender", "country", "countries", "location", "who watched", "who watches"], "who your viewers are"),
    ]

    static let scoring = ["score", "rate it", "rate my", "rate this", "rating", "grade", "out of 10", "out of ten", "/10"]

    static let predicting = [
        " will ", "predict", "forecast", "going to", "expect", "next week", "next month",
        "future", "how many more", "on track", "gonna",
    ]

    static let otherChannels = ["other channel", "other creator", "competitor", "industry", "average channel", "normal for", "typical"]

    private static let why = ["why", "what caused", "reason", "how come", "explain"]

    static func route(_ text: String, subject: AskSubject, now: Date = .now) -> AskRoute {
        let lowered = " \(text.lowercased().replacingOccurrences(of: "\u{2019}", with: "'")) "
        let suggestion = AskRules.suggestions(for: subject, now: now).first.map { "Try \u{201C}\($0.text)\u{201D}" }
            ?? "Ask again once there are more captures."

        if let missing = missingMetrics.first(where: { $0.keywords.contains(where: lowered.contains) }) {
            return .limit(AskLimit(
                reason: "YouTube's public counts don't include \(missing.name), so CreatorOS can't see it.",
                wouldAnswer: "YouTube Studio's analytics would: CreatorOS only reads public counts (views, likes, comments, subscribers and videos)."
            ))
        }
        if scoring.contains(where: lowered.contains) {
            return .limit(AskLimit(
                reason: "CreatorOS doesn't score or grade videos or channels.",
                wouldAnswer: "Comparing with your own past would. \(suggestion)."
            ))
        }
        if predicting.contains(where: lowered.contains) {
            return .limit(AskLimit(
                reason: "CreatorOS doesn't predict numbers. Nothing in YouTube's counts can say what will happen.",
                wouldAnswer: "Time would: ask again after more captures, and CreatorOS can say what actually happened."
            ))
        }
        if otherChannels.contains(where: lowered.contains) {
            return .limit(AskLimit(
                reason: "CreatorOS only compares you with your own past, never with other channels.",
                wouldAnswer: "Your own recent videos are the fair comparison. \(suggestion)."
            ))
        }

        let asksWhy = why.contains(where: lowered.contains)
        let has = { (words: [String]) in words.contains(where: lowered.contains) }
        switch subject {
        case .video:
            if has(["subscriber", " subs"]) {
                return .limit(AskLimit(
                    reason: "YouTube's public counts don't say how many subscribers one video brought in.",
                    wouldAnswer: "Your Channel shows subscribers day by day, next to the days you published."
                ))
            }
            if has(["like", "comment", "engagement", "react"]) { return route(.engagement, asksWhy, subject, now) }
            if has(["first week", "7 days", "seven days", "average", "compare", "usual", "other videos",
                    "recent videos", "better", "worse", "beat", "well", "badly", "poorly", "flop"]) {
                return route(.firstWeek, asksWhy, subject, now)
            }
            if has(["best day", "most", "biggest", "spike", "jump", "which day", "peak"]) {
                return route(.videoBestDay, asksWhy, subject, now)
            }
            if has(["grow", "since", "over time", "trend", "so far", "climb", "slow", "fast", "change"]) {
                return route(.videoGrowth, asksWhy, subject, now)
            }
            if has(["how many", "view", "latest", "number", "count", "now"]) { return route(.videoLatest, asksWhy, subject, now) }
            if asksWhy { return route(.firstWeek, asksWhy, subject, now) }
        case .channel:
            if has(["like", "comment"]) {
                return .limit(AskLimit(
                    reason: "Likes and comments are counted per video, not for the whole channel.",
                    wouldAnswer: "Open a video from the chart and ask there."
                ))
            }
            if has(["subscriber", " subs", "follower"]) { return route(.subscribersChange, asksWhy, subject, now) }
            if has(["upload", "publish", "posted", "new video", "last video", "released"]) {
                return route(.aroundPublish, asksWhy, subject, now)
            }
            if has(["best day", "most", "biggest", "spike", "jump", "which day", "peak"]) {
                return route(.channelBestDay, asksWhy, subject, now)
            }
            if has(["view", "grow", "change", "trend", "lately", "week", "month", "doing", "up", "down"]) {
                return route(.viewsChange, asksWhy, subject, now)
            }
            if asksWhy { return route(.viewsChange, asksWhy, subject, now) }
        }
        return .limit(AskLimit(
            reason: "That isn't something these numbers can answer.",
            wouldAnswer: subject.isVideo
                ? "They cover this video's views, likes and comments over time, and its first \(VideoComparison.windowDays) days next to your recent videos. \(suggestion)."
                : "They cover your channel's daily views, subscribers and videos, for up to 30 days. \(suggestion)."
        ))
    }

    private static func route(_ question: AskQuestion, _ asksWhy: Bool, _: AskSubject, _: Date) -> AskRoute {
        .question(question, asksWhy: asksWhy)
    }

    /// The facts for a route, with "why" carried onto them.
    static func resolve(_ route: AskRoute, subject: AskSubject, now: Date = .now) -> AskResolution {
        switch route {
        case .limit(let limit):
            return .limit(limit)
        case .question(let question, let asksWhy):
            let resolution = AskRules.resolve(question, subject: subject, now: now)
            guard case .facts(var facts) = resolution else { return resolution }
            facts.asksWhy = asksWhy
            return .facts(facts)
        }
    }
}
