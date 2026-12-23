//
//  VideoReadoutTests.swift
//  CreatorOSTests
//
//  How the Analyst's screen words and places a video's numbers: the
//  sentence, the two bars on one scale, likes and comments (compared,
//  hidden, latest, none), and the chart's points and window. No
//  percentages, ratios or scores anywhere.
//

import Foundation
import Testing
@testable import CreatorOS

private func capture(_ day: Int, views: Int, likes: Int? = 10, comments: Int? = 2) -> VideoCapture {
    VideoCapture(capturedAt: TestClock.days(day), viewCount: views, likeCount: likes, commentCount: comments)
}

private func video(captures: [VideoCapture], published: Int = -12) -> PublishedVideo {
    PublishedVideo(id: "v", title: "V", publishedAt: TestClock.days(published), captures: captures)
}

@Suite("Video readout: words and bars")
struct VideoReadoutWordsTests {

    @Test func theSentenceSaysTheNumbersInWords() {
        let comparison = MetricComparison(metric: .views, value: 12_400, average: 9_800, comparedCount: 10)
        #expect(VideoReadout.sentence(comparison)
            == "\(12_400.formatted()) views in the first 7 days. Your last 10 averaged \(9_800.formatted()).")
    }

    @Test func withoutAnAverageItSaysWhatAnAverageNeeds() {
        let one = MetricComparison(metric: .views, value: 500, average: nil, comparedCount: 1)
        #expect(VideoReadout.sentence(one)
            == "500 views in the first 7 days. Only 1 earlier video has a day-7 number; an average needs 3.")
        let two = MetricComparison(metric: .likes, value: 40, average: nil, comparedCount: 2)
        #expect(VideoReadout.sentence(two).contains("Only 2 earlier videos have"))
    }

    @Test func oneIsSingular() {
        #expect(VideoReadout.count(1, .likes) == "1 like")
        #expect(VideoReadout.count(1, .comments) == "1 comment")
        #expect(VideoReadout.count(2, .views) == "2 views")
    }

    @Test func noPercentagesRatiosOrScores() {
        let comparisons = [
            MetricComparison(metric: .views, value: 12_400, average: 9_800, comparedCount: 10),
            MetricComparison(metric: .comments, value: 3, average: nil, comparedCount: 2),
        ]
        for text in comparisons.map(VideoReadout.sentence) {
            #expect(!text.contains("%"))
            for word in ["percent", "ratio", "score", "times", "×"] {
                #expect(!text.localizedCaseInsensitiveContains(word))
            }
        }
    }

    @Test func barsShareOneScale() throws {
        let above = try #require(VideoReadout.bars(MetricComparison(metric: .views, value: 12_000, average: 8_000, comparedCount: 5)))
        #expect(above.video == 1)
        #expect(abs(above.average - 8_000.0 / 12_000.0) < 0.0001)

        let below = try #require(VideoReadout.bars(MetricComparison(metric: .views, value: 2_000, average: 8_000, comparedCount: 5)))
        #expect(below.average == 1)
        #expect(below.video == 0.25)
    }

    @Test func barsNeedAnAverageAndSurviveZero() throws {
        #expect(VideoReadout.bars(MetricComparison(metric: .views, value: 10, average: nil, comparedCount: 1)) == nil)
        let zero = try #require(VideoReadout.bars(MetricComparison(metric: .views, value: 0, average: 0, comparedCount: 3)))
        #expect(zero.video == 0 && zero.average == 0)
    }
}

@Suite("Video readout: likes and comments")
struct VideoReadoutRowsTests {

    @Test func comparedWhenTheComparisonHasThem() {
        let likes = MetricComparison(metric: .likes, value: 300, average: 250, comparedCount: 4)
        let rows = VideoReadout.rows(for: video(captures: [capture(0, views: 9_000)]), comparisons: [likes])
        #expect(rows == [.compared(likes), .latest(.comments, 2, TestClock.now)])
    }

    @Test func hiddenWhenYouTubeHidesThem() {
        let rows = VideoReadout.rows(for: video(captures: [capture(0, views: 9_000, likes: nil, comments: nil)]), comparisons: [])
        #expect(rows == [.hidden(.likes), .hidden(.comments)])
    }

    @Test func latestUsesTheNewestCapture() {
        let captures = [capture(-2, views: 100, likes: 5), capture(0, views: 200, likes: 9)]
        let rows = VideoReadout.rows(for: video(captures: captures), comparisons: [])
        #expect(rows.first == .latest(.likes, 9, TestClock.now))
    }

    @Test func noneWithoutACapture() {
        #expect(VideoReadout.rows(for: video(captures: []), comparisons: []) == [.none(.likes), .none(.comments)])
    }
}

@Suite("Video readout: chart")
struct VideoReadoutChartTests {

    @Test func pointsAreRealCapturesSplitAtLongGaps() {
        let captures = [-10, -9, -8, -4, -3, 0].map { capture($0, views: 1_000 + $0) }
        let points = VideoReadout.points(video(captures: captures))
        #expect(points.count == captures.count)
        #expect(points.map(\.segment) == [0, 0, 0, 1, 1, 2])
        #expect(points.map(\.value) == captures.map(\.viewCount))
    }

    @Test func pointsAreOldestFirst() {
        let points = VideoReadout.points(video(captures: [capture(0, views: 2), capture(-1, views: 1)]))
        #expect(points.map(\.value) == [1, 2])
    }

    @Test func theWindowRunsFromPublishToTheEndOfTheLatestCapture() throws {
        let window = try #require(VideoReadout.window(video(captures: [capture(-5, views: 1), capture(0, views: 2)], published: -6)))
        let calendar = Calendar.current
        #expect(window.lowerBound == calendar.startOfDay(for: TestClock.days(-6)))
        #expect(window.upperBound == calendar.startOfDay(for: TestClock.days(1)))
        #expect(VideoReadout.window(video(captures: [])) == nil)
    }
}
