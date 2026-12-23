//
//  GrowthAdvice.swift
//  CreatorOS
//
//  The Growth tab's rules, in code (DESIGN.md rules 6 and 7): the lead
//  sentence from real captures, which advice comes first, the one next
//  step each insight leads to, and how published videos sort. Pure, so
//  it's all tested without a view or a network.
//
//  The insights themselves come from the server's rule-based Growth Coach
//  (src/lib/growth-coach/coach.ts on the web), with stable ids. Where an
//  insight leads is a presentation decision, so it's mapped here, like
//  the web's insightActions.ts.
//

import Foundation

nonisolated enum GrowthAdvice {

    // MARK: Sections

    /// "Try next": recommendations and hypotheses the creator hasn't
    /// marked yet. Recommendations before hypotheses, then by confidence
    /// (high first), then in the server's order.
    static func tryNext(_ insights: [CoachInsight], marked: Set<CoachInsight.ID> = []) -> [CoachInsight] {
        insights.enumerated()
            .filter { isAdvice($0.element) && !marked.contains($0.element.id) }
            .sorted { a, b in
                let aKey = (kindRank(a.element.type), confidenceRank(a.element.confidence), a.offset)
                let bKey = (kindRank(b.element.type), confidenceRank(b.element.confidence), b.offset)
                return aKey < bKey
            }
            .map(\.element)
    }

    /// "What the numbers say": facts and patterns, in the server's order.
    static func numbersSay(_ insights: [CoachInsight]) -> [CoachInsight] {
        insights.filter { !isAdvice($0) }
    }

    /// The one insight Home shows: the best supported advice, else the
    /// first thing the numbers say.
    static func top(_ insights: [CoachInsight], marked: Set<CoachInsight.ID> = []) -> CoachInsight? {
        tryNext(insights, marked: marked).first ?? numbersSay(insights).first
    }

    /// Something to try (and mark), rather than something observed.
    static func isAdvice(_ insight: CoachInsight) -> Bool {
        insight.type == .recommendation || insight.type == .hypothesis
    }

    private static func kindRank(_ kind: InsightKind) -> Int {
        switch kind {
        case .recommendation: 0
        case .hypothesis: 1
        case .pattern, .fact: 2
        }
    }

    private static func confidenceRank(_ confidence: InsightConfidence) -> Int {
        switch confidence {
        case .high: 0
        case .medium: 1
        case .exploratory: 2
        }
    }

    // MARK: The lead sentence

    /// One sentence from the channel's real captures (YouTube's lifetime
    /// view count), kind in its wording and never a cause. Nil with no
    /// captures at all.
    static func headline(history: [ChannelSnapshot]) -> String? {
        guard let last = history.last else { return nil }
        guard history.count >= 2, let first = history.first else {
            return "YouTube has reported your channel once so far. A trend appears after a second day."
        }
        let change = last.viewCount - first.viewCount
        let since = first.capturedAt.formatted(.dateTime.month(.wide).day())
        if change > 0 { return "Views are up \(change.formatted()) since \(since)." }
        if change < 0 { return "Views are down \((-change).formatted()) since \(since)." }
        return "Views haven't changed since \(since)."
    }

    // MARK: Videos

    enum VideoOrder: String, CaseIterable, Identifiable, Sendable {
        case newest, mostViews

        var id: Self { self }

        var label: String {
            switch self {
            case .newest: "Newest"
            case .mostViews: "Most Views"
            }
        }
    }

    /// Newest by YouTube's publish date, or most views by the latest
    /// capture (videos with no capture last). Ties keep the newest first.
    static func sorted(_ videos: [PublishedVideo], by order: VideoOrder) -> [PublishedVideo] {
        let newest = videos.sorted { $0.publishedAt > $1.publishedAt }
        switch order {
        case .newest:
            return newest
        case .mostViews:
            return newest.enumerated().sorted { a, b in
                let aViews = a.element.latest?.viewCount ?? -1
                let bViews = b.element.latest?.viewCount ?? -1
                return aViews != bViews ? aViews > bViews : a.offset < b.offset
            }
            .map(\.element)
        }
    }

    // MARK: A lesson from the creator

    /// The creator's answer to "What happened?", saved word for word, with
    /// which advice it was about. It records what the creator saw; it
    /// never says the advice caused it.
    static func lesson(answer: String, about insight: CoachInsight) -> NewMemoryEntry? {
        let trimmed = answer.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return NewMemoryEntry(
            category: .lesson,
            text: "Tried \u{201C}\(GrowthStep.adviceName(for: insight))\u{201D}. What happened: \(trimmed)",
            source: .you
        )
    }
}

// MARK: - Next steps

/// The one next step an insight leads to, mapped in code from its stable
/// id. Unknown ids have none, and show no button.
nonisolated enum GrowthStep: Hashable, Sendable {
    /// Give the next video a due date.
    case setNextDueDate
    /// Capture an idea in Idea Lab.
    case startIdea
    /// The newest published video, compared with the ones before it.
    case compareRecentVideos

    static func step(for insightID: CoachInsight.ID) -> GrowthStep? {
        switch insightID {
        case "recommendation-consistency": .setNextDueDate
        case "recommendation-momentum": .startIdea
        case "hypothesis-decline-reason": .compareRecentVideos
        default: nil
        }
    }

    var title: String {
        switch self {
        case .setNextDueDate: "Set a Due Date"
        case .startIdea: "Start an Idea"
        case .compareRecentVideos: "Compare Recent Videos"
        }
    }

    var systemImage: String {
        switch self {
        case .setNextDueDate: "calendar.badge.plus"
        case .startIdea: "lightbulb"
        case .compareRecentVideos: "chart.bar.xaxis"
        }
    }

    var hint: String {
        switch self {
        case .setNextDueDate: "Sets a due date for your next video"
        case .startIdea: "Saves a new idea to Idea Lab"
        case .compareRecentVideos: "Opens your newest video next to the ones before it"
        }
    }

    /// A short name for the advice, for the creator's lesson note.
    static func adviceName(for insight: CoachInsight) -> String {
        switch insight.id {
        case "recommendation-consistency": return "a steadier upload schedule"
        case "recommendation-momentum": return "keeping a similar style for the next few videos"
        case "hypothesis-decline-reason": return "reviewing my last few uploads"
        default:
            // The first sentence of the message, as the server wrote it.
            let sentence = insight.message.split(separator: ".", maxSplits: 1).first.map(String.init) ?? insight.message
            return sentence.trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }
}
