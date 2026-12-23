//
//  ChannelSeries.swift
//  CreatorOS
//
//  Channel detail's rules (DESIGN.md rule 6), pure and tested: which
//  ranges to offer, the points to plot (split where a gap is too long to
//  draw across), the sentence above the chart, which capture a scrub lands
//  on, and which days had a video published.
//
//  Only `dashboard.history` is used: real daily captures, 30 days at most,
//  because YouTube's policy doesn't let older data be kept. So there's
//  never a 90-day or one-year range.
//

import Foundation

nonisolated enum ChannelSeries {

    enum Metric: String, CaseIterable, Identifiable, Sendable {
        case views, subscribers, videos

        var id: Self { self }

        var label: String {
            switch self {
            case .views: "Views"
            case .subscribers: "Subscribers"
            case .videos: "Videos"
            }
        }

        /// How the sentence names it.
        fileprivate var subject: String {
            switch self {
            case .views: "Views"
            case .subscribers: "Subscribers"
            case .videos: "Published videos"
            }
        }

        func value(of snapshot: ChannelSnapshot) -> Int {
            switch self {
            case .views: snapshot.viewCount
            case .subscribers: snapshot.subscriberCount
            case .videos: snapshot.videoCount
            }
        }
    }

    enum Range: Int, CaseIterable, Identifiable, Comparable, Sendable {
        case week = 7, twoWeeks = 14, month = 30

        var id: Self { self }
        var days: Int { rawValue }
        var label: String { "\(rawValue) Days" }

        static func < (lhs: Range, rhs: Range) -> Bool { lhs.rawValue < rhs.rawValue }
    }

    /// One real capture on the chart.
    struct Point: Identifiable, Hashable, Sendable {
        var id: Date { date }
        let date: Date
        let value: Int
        /// Points in the same segment are joined by the line; a new
        /// segment starts after a gap too long to draw across.
        let segment: Int
    }

    /// The days a video was published, in the chart's window.
    struct PublishDay: Identifiable, Hashable, Sendable {
        var id: Date { day }
        /// The start of that day.
        let day: Date
        let videos: [PublishedVideo]
    }

    /// The line is not drawn between captures further apart than this.
    static let longestDrawnGap = 2

    // MARK: Ranges

    /// The shortest range always; a longer one only when there are captures
    /// beyond the next shorter one. Counted back from the latest capture.
    static func availableRanges(_ history: [ChannelSnapshot], calendar: Calendar = .current) -> [Range] {
        guard let latest = history.map(\.capturedAt).max() else { return [] }
        let oldest = history.map { dayCount(from: $0.capturedAt, to: latest, calendar: calendar) }.max() ?? 0
        var ranges: [Range] = [.week]
        for (shorter, longer) in zip(Range.allCases, Range.allCases.dropFirst()) where oldest >= shorter.days {
            ranges.append(longer)
        }
        return ranges
    }

    /// The days the range covers: whole days, ending on the latest
    /// capture's day.
    static func window(_ history: [ChannelSnapshot], range: Range, calendar: Calendar = .current) -> ClosedRange<Date>? {
        guard let latest = history.map(\.capturedAt).max() else { return nil }
        let lastDay = calendar.startOfDay(for: latest)
        guard let start = calendar.date(byAdding: .day, value: -(range.days - 1), to: lastDay),
              let end = calendar.date(byAdding: .day, value: 1, to: lastDay) else { return nil }
        return start...end
    }

    // MARK: Points

    /// The captures in the range, oldest first, split into segments where
    /// two captures are more than `longestDrawnGap` days apart.
    static func points(
        _ history: [ChannelSnapshot], metric: Metric, range: Range, calendar: Calendar = .current
    ) -> [Point] {
        guard let window = window(history, range: range, calendar: calendar) else { return [] }
        let inRange = history
            .filter { window.contains($0.capturedAt) }
            .map { (date: $0.capturedAt, value: metric.value(of: $0)) }
        return segmented(inRange, calendar: calendar)
    }

    /// Any dated counts as points, oldest first, split into runs where two
    /// are more than `longestDrawnGap` days apart. Shared with a video's
    /// captures (VideoReadout).
    static func segmented(_ values: [(date: Date, value: Int)], calendar: Calendar = .current) -> [Point] {
        var segment = 0
        var previous: Date?
        return values.sorted { $0.date < $1.date }.map { item in
            if let previous, dayCount(from: previous, to: item.date, calendar: calendar) > longestDrawnGap {
                segment += 1
            }
            previous = item.date
            return Point(date: item.date, value: item.value, segment: segment)
        }
    }

    /// The capture closest in time to where the finger is.
    static func nearest(to date: Date, in points: [Point]) -> Point? {
        points.min { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) }
    }

    // MARK: The sentence

    /// "Views are up 6,220 since December 16." From the first and last
    /// capture in the range, in kind words, never a cause. Nil with none.
    static func sentence(_ points: [Point], metric: Metric) -> String? {
        guard let last = points.last, let first = points.first else { return nil }
        guard points.count >= 2 else {
            return "YouTube has reported your channel once so far. A trend appears after a second day."
        }
        let change = last.value - first.value
        let since = first.date.formatted(.dateTime.month(.wide).day())
        if change > 0 { return "\(metric.subject) are up \(change.formatted()) since \(since)." }
        if change < 0 { return "\(metric.subject) are down \((-change).formatted()) since \(since)." }
        return "\(metric.subject) haven't changed since \(since)."
    }

    /// "Views: rising from 41,200 to 47,420 over 7 captures, Dec 16 to
    /// Dec 22." What VoiceOver says for the whole chart.
    static func summary(_ points: [Point], metric: Metric) -> String {
        guard let first = points.first, let last = points.last, points.count >= 2 else {
            return "\(metric.label): not enough captures for a trend."
        }
        let day = Date.FormatStyle.dateTime.month(.abbreviated).day()
        let span = "over \(points.count) captures, \(first.date.formatted(day)) to \(last.date.formatted(day))"
        let shape = last.value > first.value ? "rising from \(first.value.formatted()) to \(last.value.formatted())"
            : last.value < first.value ? "falling from \(first.value.formatted()) to \(last.value.formatted())"
            : "flat at \(last.value.formatted())"
        let gaps = last.segment > 0 ? " Some days have no capture." : ""
        return "\(metric.label): \(shape) \(span).\(gaps)"
    }

    // MARK: Published videos

    /// Days in the window with a video published, oldest first.
    static func publishDays(
        _ videos: [PublishedVideo], in window: ClosedRange<Date>, calendar: Calendar = .current
    ) -> [PublishDay] {
        let grouped = Dictionary(grouping: videos.filter { window.contains($0.publishedAt) }) {
            calendar.startOfDay(for: $0.publishedAt)
        }
        return grouped
            .map { PublishDay(day: $0.key, videos: $0.value.sorted { $0.publishedAt < $1.publishedAt }) }
            .sorted { $0.day < $1.day }
    }

    // MARK: Helpers

    /// Calendar days from one date to another (0 on the same day).
    static func dayCount(from start: Date, to end: Date, calendar: Calendar = .current) -> Int {
        calendar.dateComponents([.day], from: calendar.startOfDay(for: start), to: calendar.startOfDay(for: end)).day ?? 0
    }
}
