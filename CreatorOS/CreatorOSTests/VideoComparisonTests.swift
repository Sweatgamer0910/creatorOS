//
//  VideoComparisonTests.swift
//  CreatorOSTests
//
//  The Analyst's simple math on YouTube's own counts: the count at day 7,
//  the average of the last 10 videos at the same age, and the difference.
//  No scores, no estimates, nothing YouTube didn't report.
//

import Foundation
import Testing
@testable import CreatorOS

@Suite("Video comparison math")
struct VideoComparisonTests {

    private let fixture = AnalystFixture()

    private func comparison(_ metric: VideoMetric, in comparisons: [MetricComparison]) -> MetricComparison? {
        comparisons.first { $0.metric == metric }
    }

    @Test func viewsAtDaySevenAreComparedWithTheAverageOfEarlierVideos() throws {
        let comparisons = VideoComparison.comparisons(for: fixture.latest, among: fixture.all)
        let views = try #require(comparison(.views, in: comparisons))

        #expect(views.value == 900)
        #expect(views.average == 700)          // (600 + 700 + 800) / 3
        #expect(views.comparedCount == 3)
        #expect(views.difference == 200)
        #expect(views.differenceText == "200 more than your average")
    }

    @Test func noAverageUntilThreeVideosHaveTheCount() throws {
        // Likes are hidden on one earlier video, so only two can be compared.
        let comparisons = VideoComparison.comparisons(for: fixture.latest, among: fixture.all)
        let likes = try #require(comparison(.likes, in: comparisons))

        #expect(likes.value == 50)
        #expect(likes.average == nil)
        #expect(likes.comparedCount == 2)
        #expect(likes.differenceText == nil)
    }

    @Test func aCountYouTubeNeverReportedIsLeftOut() {
        let comparisons = VideoComparison.comparisons(for: fixture.latest, among: fixture.all)
        #expect(comparison(.comments, in: comparisons) == nil)
    }

    @Test func theDaySevenCaptureMustBeInsideTheWindow() {
        let published = TestClock.days(-20)
        let early = VideoCapture(capturedAt: TestClock.hours(-1, from: TestClock.days(7, from: published)), viewCount: 1)
        let first = VideoCapture(capturedAt: TestClock.hours(2, from: TestClock.days(7, from: published)), viewCount: 2)
        let second = VideoCapture(capturedAt: TestClock.hours(20, from: TestClock.days(7, from: published)), viewCount: 3)
        let late = VideoCapture(capturedAt: TestClock.hours(25, from: TestClock.days(7, from: published)), viewCount: 4)

        let video = PublishedVideo(id: "v", title: "V", publishedAt: published, captures: [late, second, early, first])
        #expect(VideoComparison.capture(atWindowOf: video)?.viewCount == 2)

        let missed = PublishedVideo(id: "m", title: "M", publishedAt: published, captures: [early, late])
        #expect(VideoComparison.capture(atWindowOf: missed) == nil)
    }

    @Test func aVideoTooNewForDaySevenHasNoComparisons() {
        let young = AnalystFixture.video(id: "young", publishedDaysAgo: 3, dayOneViews: 100, daySevenViews: 0, likes: nil)
        let onlyDayOne = PublishedVideo(
            id: young.id, title: young.title, publishedAt: young.publishedAt, captures: [young.captures[0]]
        )
        #expect(VideoComparison.comparisons(for: onlyDayOne, among: [onlyDayOne] + fixture.all).isEmpty)
    }

    @Test func onlyTheTenMostRecentEarlierVideosCount() {
        let earlier = (1...12).map { index in
            AnalystFixture.video(
                id: "e\(index)", publishedDaysAgo: 10 + index * 5,
                dayOneViews: 1, daySevenViews: index <= 10 ? 100 : 10_000, likes: nil
            )
        }
        let newer = AnalystFixture.video(id: "newer", publishedDaysAgo: 2, dayOneViews: 1, daySevenViews: 99_999, likes: nil)
        let all = [fixture.latest, newer] + earlier

        let previous = VideoComparison.previous(to: fixture.latest, in: all)
        #expect(previous.count == 10)
        #expect(previous.map(\.id) == (1...10).map { "e\($0)" })   // newest first, never a newer video

        let views = VideoComparison.comparisons(for: fixture.latest, among: all).first { $0.metric == .views }
        #expect(views?.average == 100)
    }

    @Test func theAverageIsRoundedToAWholeCount() throws {
        let latest = AnalystFixture.video(id: "l", publishedDaysAgo: 10, dayOneViews: 1, daySevenViews: 5, likes: nil)
        let earlier = [1, 2, 2].enumerated().map { index, views in
            AnalystFixture.video(id: "x\(index)", publishedDaysAgo: 20 + index, dayOneViews: 0, daySevenViews: views, likes: nil)
        }
        let views = try #require(VideoComparison.comparisons(for: latest, among: [latest] + earlier).first)
        #expect(views.average == 2)  // 5 / 3 = 1.67
    }

    @Test(arguments: [
        (value: 700, average: 700, text: "The same as your average"),
        (value: 650, average: 700, text: "50 fewer than your average"),
        (value: 701, average: 700, text: "1 more than your average"),
    ])
    func differencesAreSaidPlainly(value: Int, average: Int, text: String) {
        let comparison = MetricComparison(metric: .views, value: value, average: average, comparedCount: 3)
        #expect(comparison.differenceText == text)
    }

    @Test func theWindowDateIsSevenDaysAfterPublishing() {
        #expect(VideoComparison.windowDate(for: fixture.latest) == TestClock.days(7, from: fixture.latest.publishedAt))
    }
}
