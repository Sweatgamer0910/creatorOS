//
//  ChannelSeriesTests.swift
//  CreatorOSTests
//
//  Channel detail's rules: which ranges are offered, where the line
//  breaks, the sentence (rising, flat and falling), scrubbing, and which
//  days had a video published. Fixed dates at noon.
//

import Foundation
import Testing
@testable import CreatorOS

/// One capture `day` days from TestClock.now.
private func capture(_ day: Int, views: Int = 1_000, subscribers: Int = 100, videos: Int = 10) -> ChannelSnapshot {
    ChannelSnapshot(capturedAt: TestClock.days(day), subscriberCount: subscribers, viewCount: views, videoCount: videos)
}

/// A capture each day from `first` to `last` (inclusive), skipping `missing`.
private func daily(_ first: Int, _ last: Int, missing: Set<Int> = []) -> [ChannelSnapshot] {
    (first...last).filter { !missing.contains($0) }.map { capture($0, views: 1_000 + ($0 - first) * 10) }
}

private func day(_ offset: Int) -> String {
    TestClock.days(offset).formatted(.dateTime.month(.wide).day())
}

@Suite("Channel detail: ranges")
struct ChannelRangeTests {

    @Test func noCapturesOfferNothing() {
        #expect(ChannelSeries.availableRanges([]).isEmpty)
    }

    @Test func aWeekOrLessOffersOnlySevenDays() {
        #expect(ChannelSeries.availableRanges([capture(0)]) == [.week])
        #expect(ChannelSeries.availableRanges(daily(-6, 0)) == [.week])
    }

    @Test func fourteenNeedsACaptureBeyondSevenDays() {
        // 7 days back is outside the 7-day window (today and the 6 before).
        #expect(ChannelSeries.availableRanges(daily(-7, 0)) == [.week, .twoWeeks])
        #expect(ChannelSeries.availableRanges(daily(-13, 0)) == [.week, .twoWeeks])
    }

    @Test func thirtyNeedsACaptureBeyondFourteenDays() {
        #expect(ChannelSeries.availableRanges(daily(-14, 0)) == [.week, .twoWeeks, .month])
        #expect(ChannelSeries.availableRanges(daily(-29, 0)) == [.week, .twoWeeks, .month])
    }

    @Test func rangesCountBackFromTheLatestCaptureNotToday() {
        // Captures stopped five days ago; the week still ends on the last one.
        #expect(ChannelSeries.availableRanges(daily(-11, -5)) == [.week])
    }

    @Test func neverMoreThanThirtyDays() {
        // Even if the server sent older captures, no 90-day or year range exists.
        #expect(ChannelSeries.availableRanges(daily(-120, 0)).max() == .month)
        #expect(ChannelSeries.Range.allCases.map(\.days) == [7, 14, 30])
    }

    @Test func pointsStayInsideTheRange() {
        let history = daily(-20, 0)
        #expect(ChannelSeries.points(history, metric: .views, range: .week).count == 7)
        #expect(ChannelSeries.points(history, metric: .views, range: .twoWeeks).count == 14)
        #expect(ChannelSeries.points(history, metric: .views, range: .month).count == 21)
    }
}

@Suite("Channel detail: gaps")
struct ChannelGapTests {

    @Test func dailyCapturesAreOneLine() {
        let points = ChannelSeries.points(daily(-6, 0), metric: .views, range: .week)
        #expect(Set(points.map(\.segment)) == [0])
    }

    @Test func oneOrTwoDaysApartStillJoin() {
        // One missing day: captures two days apart, drawn across.
        let points = ChannelSeries.points(daily(-6, 0, missing: [-3]), metric: .views, range: .week)
        #expect(Set(points.map(\.segment)) == [0])
    }

    @Test func moreThanTwoDaysApartBreaksTheLine() {
        // -4 to -1 is three days: a new run starts at -1.
        let points = ChannelSeries.points(daily(-6, 0, missing: [-3, -2]), metric: .views, range: .week)
        #expect(points.map(\.segment) == [0, 0, 0, 1, 1])
    }

    @Test func everyLongGapStartsANewRun() {
        let history = daily(-29, 0, missing: [-25, -24, -23, -10, -9, -8, -7])
        let points = ChannelSeries.points(history, metric: .views, range: .month)
        #expect(Set(points.map(\.segment)) == [0, 1, 2])
        #expect(points.count == 23)
    }

    @Test func pointsAreOldestFirstEvenIfTheServerIsnt() {
        let points = ChannelSeries.points(daily(-3, 0).reversed(), metric: .views, range: .week)
        #expect(points.map(\.date) == (-3...0).map { TestClock.days($0) })
    }
}

@Suite("Channel detail: the sentence")
struct ChannelSentenceTests {

    private func sentence(_ history: [ChannelSnapshot], _ metric: ChannelSeries.Metric) -> String? {
        ChannelSeries.sentence(ChannelSeries.points(history, metric: metric, range: .month), metric: metric)
    }

    @Test func rising() {
        #expect(sentence([capture(-6, views: 41_200), capture(0, views: 47_420)], .views)
            == "Views are up \(6_220.formatted()) since \(day(-6)).")
    }

    @Test func falling() {
        #expect(sentence([capture(-3, subscribers: 1_251), capture(0, subscribers: 1_240)], .subscribers)
            == "Subscribers are down 11 since \(day(-3)).")
    }

    @Test func flat() {
        #expect(sentence([capture(-5, videos: 41), capture(-2, videos: 41), capture(0, videos: 41)], .videos)
            == "Published videos haven't changed since \(day(-5)).")
    }

    @Test func aDipInTheMiddleDoesntChangeTheEnds() {
        let history = [capture(-4, views: 500), capture(-2, views: 100), capture(0, views: 600)]
        #expect(sentence(history, .views) == "Views are up 100 since \(day(-4)).")
    }

    @Test func oneCaptureTeachesAndNoneSaysNothing() {
        #expect(sentence([capture(0)], .views) == "YouTube has reported your channel once so far. A trend appears after a second day.")
        #expect(sentence([], .views) == nil)
    }

    @Test func theSentenceFollowsTheRange() {
        // The 7-day sentence starts 6 days back, not at the oldest capture.
        let history = daily(-20, 0)
        let week = ChannelSeries.points(history, metric: .views, range: .week)
        #expect(ChannelSeries.sentence(week, metric: .views) == "Views are up 60 since \(day(-6)).")
    }

    @Test func kindWordsAndNoCause() {
        let down = sentence([capture(-1, views: 900), capture(0, views: 100)], .views) ?? ""
        for word in ["poor", "failing", "bad", "because", "caused"] {
            #expect(!down.localizedCaseInsensitiveContains(word))
        }
    }

    @Test func theSummaryNamesShapeSpanAndGaps() {
        let points = ChannelSeries.points(daily(-6, 0, missing: [-3, -2]), metric: .views, range: .week)
        let summary = ChannelSeries.summary(points, metric: .views)
        #expect(summary.hasPrefix("Views: rising from 1,000 to 1,060 over 5 captures"))
        #expect(summary.hasSuffix("Some days have no capture."))
        let flat = ChannelSeries.points([capture(-1), capture(0)], metric: .views, range: .week)
        #expect(ChannelSeries.summary(flat, metric: .views).hasPrefix("Views: flat at 1,000"))
    }
}

@Suite("Channel detail: scrubbing and publish days")
struct ChannelScrubTests {

    @Test func scrubbingSnapsToTheNearestCapture() {
        let points = ChannelSeries.points(daily(-6, 0, missing: [-3]), metric: .views, range: .week)
        let nearMinusTwo = TestClock.days(-2).addingTimeInterval(-3 * 3_600)
        #expect(ChannelSeries.nearest(to: nearMinusTwo, in: points)?.date == TestClock.days(-2))
        // Past the end, the latest.
        #expect(ChannelSeries.nearest(to: TestClock.days(3), in: points)?.date == TestClock.now)
        #expect(ChannelSeries.nearest(to: .now, in: []) == nil)
    }

    @Test func publishDaysGroupByDayInsideTheWindow() throws {
        let videos = [
            PublishedVideo(id: "a", title: "A", publishedAt: TestClock.days(-2).addingTimeInterval(-3_600), captures: []),
            PublishedVideo(id: "b", title: "B", publishedAt: TestClock.days(-2).addingTimeInterval(3_600), captures: []),
            PublishedVideo(id: "c", title: "C", publishedAt: TestClock.days(-5), captures: []),
            PublishedVideo(id: "old", title: "Old", publishedAt: TestClock.days(-20), captures: []),
        ]
        let window = try #require(ChannelSeries.window(daily(-6, 0), range: .week))
        let days = ChannelSeries.publishDays(videos, in: window)

        #expect(days.map { $0.videos.map(\.id) } == [["c"], ["a", "b"]])
        #expect(days.first?.day == Calendar.current.startOfDay(for: TestClock.days(-5)))
    }
}
