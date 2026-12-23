//
//  VideoReadout.swift
//  CreatorOS
//
//  How the Analyst's screen says a video's numbers (DESIGN.md rule 6):
//  the comparison in words, the two bars on one scale, which counts
//  YouTube hides, and the captures as chart points. The math itself stays
//  in VideoComparison; this only words and places it. No percentages,
//  ratios or scores.
//

import Foundation

nonisolated enum VideoReadout {

    // MARK: Words

    /// "12,400 views in the first 7 days. Your last 10 averaged 9,800."
    /// Without enough earlier videos, says what an average needs instead.
    static func sentence(_ comparison: MetricComparison) -> String {
        let days = VideoComparison.windowDays
        let first = "\(count(comparison.value, comparison.metric)) in the first \(days) days."
        guard let average = comparison.average else {
            let earlier = comparison.comparedCount == 1 ? "earlier video has" : "earlier videos have"
            return "\(first) Only \(comparison.comparedCount) \(earlier) a day-\(days) number; an average needs \(VideoComparison.minimumCompared)."
        }
        return "\(first) Your last \(comparison.comparedCount) averaged \(average.formatted())."
    }

    /// "1 like", "1,610 views".
    static func count(_ value: Int, _ metric: VideoMetric) -> String {
        let noun = metric.label.lowercased()
        return "\(value.formatted()) \(value == 1 ? String(noun.dropLast()) : noun)"
    }

    // MARK: Bars

    /// The two bars' lengths on one scale, the longer filling the width.
    /// Nil without an average. Only lengths: nothing is shown as a share.
    static func bars(_ comparison: MetricComparison) -> (video: Double, average: Double)? {
        guard let average = comparison.average else { return nil }
        let top = Double(max(comparison.value, average, 1))
        return (Double(comparison.value) / top, Double(average) / top)
    }

    // MARK: Likes and comments

    /// What a likes or comments row says.
    enum Row: Hashable, Sendable {
        /// Compared with earlier videos at day 7.
        case compared(MetricComparison)
        /// YouTube hides it on this video (the creator turned it off).
        case hidden(VideoMetric)
        /// No comparison yet: the latest count, as of its capture.
        case latest(VideoMetric, Int, Date)
        /// Nothing captured yet.
        case none(VideoMetric)
    }

    /// Likes and comments, in that order: compared when the comparison has
    /// them, hidden when YouTube hides them, else the latest count.
    static func rows(for video: PublishedVideo, comparisons: [MetricComparison]) -> [Row] {
        [VideoMetric.likes, .comments].map { metric in
            if let comparison = comparisons.first(where: { $0.metric == metric }) {
                return .compared(comparison)
            }
            guard let latest = video.latest else { return .none(metric) }
            guard let value = metric.value(in: latest) else { return .hidden(metric) }
            return .latest(metric, value, latest.capturedAt)
        }
    }

    // MARK: Chart

    /// The video's captured views as chart points, split at long gaps.
    static func points(_ video: PublishedVideo, calendar: Calendar = .current) -> [ChannelSeries.Point] {
        ChannelSeries.segmented(video.captures.map { (date: $0.capturedAt, value: $0.viewCount) }, calendar: calendar)
    }

    /// From the publish day to the end of the latest capture's day.
    static func window(_ video: PublishedVideo, calendar: Calendar = .current) -> ClosedRange<Date>? {
        guard let last = video.captures.map(\.capturedAt).max() else { return nil }
        let start = calendar.startOfDay(for: min(video.publishedAt, last))
        guard let end = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: last)) else { return nil }
        return start...end
    }
}
