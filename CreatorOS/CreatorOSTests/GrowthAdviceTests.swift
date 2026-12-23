//
//  GrowthAdviceTests.swift
//  CreatorOSTests
//
//  The Growth tab's rules: which advice comes first, where each insight
//  leads, the lead sentence, how videos sort, and the creator's lesson.
//

import Foundation
import Testing
@testable import CreatorOS

private func insight(_ id: String, _ type: InsightKind, _ confidence: InsightConfidence, message: String = "Message.") -> CoachInsight {
    CoachInsight(id: id, type: type, confidence: confidence, message: message)
}

private func snapshot(day: Int, views: Int) -> ChannelSnapshot {
    ChannelSnapshot(capturedAt: TestClock.days(day), subscriberCount: 100, viewCount: views, videoCount: 10)
}

private func video(_ id: String, publishedDay: Int, views: Int?) -> PublishedVideo {
    PublishedVideo(
        id: id, title: "Video \(id)", publishedAt: TestClock.days(publishedDay),
        captures: views.map { [VideoCapture(capturedAt: TestClock.now, viewCount: $0)] } ?? []
    )
}

@Suite("Growth: ordering")
struct GrowthOrderingTests {

    let insights = [
        insight("fact", .fact, .high),
        insight("hyp-high", .hypothesis, .high),
        insight("rec-exploratory", .recommendation, .exploratory),
        insight("pattern", .pattern, .high),
        insight("rec-medium-a", .recommendation, .medium),
        insight("hyp-exploratory", .hypothesis, .exploratory),
        insight("rec-medium-b", .recommendation, .medium),
        insight("rec-high", .recommendation, .high),
    ]

    @Test func recommendationsComeBeforeHypothesesThenConfidenceThenServerOrder() {
        #expect(GrowthAdvice.tryNext(insights).map(\.id) == [
            "rec-high", "rec-medium-a", "rec-medium-b", "rec-exploratory", "hyp-high", "hyp-exploratory",
        ])
    }

    @Test func markedAdviceLeavesTryNext() {
        let open = GrowthAdvice.tryNext(insights, marked: ["rec-high", "hyp-high"])
        #expect(open.map(\.id) == ["rec-medium-a", "rec-medium-b", "rec-exploratory", "hyp-exploratory"])
    }

    @Test func factsAndPatternsKeepTheServersOrder() {
        #expect(GrowthAdvice.numbersSay(insights).map(\.id) == ["fact", "pattern"])
    }

    @Test func topIsTheBestOpenAdviceElseTheFirstObservation() {
        #expect(GrowthAdvice.top(insights)?.id == "rec-high")
        let allMarked = Set(GrowthAdvice.tryNext(insights).map(\.id))
        #expect(GrowthAdvice.top(insights, marked: allMarked)?.id == "fact")
        #expect(GrowthAdvice.top([]) == nil)
    }
}

@Suite("Growth: next steps")
struct GrowthStepTests {

    @Test func stableIDsMapToOneStep() {
        #expect(GrowthStep.step(for: "recommendation-consistency") == .setNextDueDate)
        #expect(GrowthStep.step(for: "recommendation-momentum") == .startIdea)
        #expect(GrowthStep.step(for: "hypothesis-decline-reason") == .compareRecentVideos)
    }

    @Test func unknownIDsHaveNoStep() {
        for id in ["fact-overview", "pattern-trend-up", "pattern-trend-down", "pattern-trend-steady",
                   "pattern-insufficient-trend-data", "recommendation-something-new", ""] {
            #expect(GrowthStep.step(for: id) == nil)
        }
    }

    @Test func everyStepHasAButton() {
        let steps: [GrowthStep] = [.setNextDueDate, .startIdea, .compareRecentVideos]
        #expect(steps.map(\.title) == ["Set a Due Date", "Start an Idea", "Compare Recent Videos"])
        #expect(steps.allSatisfy { !$0.systemImage.isEmpty && !$0.hint.isEmpty })
    }
}

@Suite("Growth: the lead sentence")
struct GrowthHeadlineTests {

    private func day(_ offset: Int) -> String {
        TestClock.days(offset).formatted(.dateTime.month(.wide).day())
    }

    @Test func noCapturesSaysNothing() {
        #expect(GrowthAdvice.headline(history: []) == nil)
    }

    @Test func oneCaptureTeaches() {
        let line = GrowthAdvice.headline(history: [snapshot(day: 0, views: 500)])
        #expect(line == "YouTube has reported your channel once so far. A trend appears after a second day.")
    }

    @Test func upDownAndUnchangedComeFromTheFirstAndLastCapture() {
        #expect(GrowthAdvice.headline(history: [snapshot(day: -6, views: 1_000), snapshot(day: -3, views: 900), snapshot(day: 0, views: 2_250)])
            == "Views are up \(1_250.formatted()) since \(day(-6)).")
        #expect(GrowthAdvice.headline(history: [snapshot(day: -2, views: 800), snapshot(day: 0, views: 790)])
            == "Views are down 10 since \(day(-2)).")
        #expect(GrowthAdvice.headline(history: [snapshot(day: -2, views: 800), snapshot(day: 0, views: 800)])
            == "Views haven't changed since \(day(-2)).")
    }
}

@Suite("Growth: videos")
struct GrowthVideoOrderTests {

    let videos = [
        video("old-popular", publishedDay: -20, views: 5_000),
        video("new-quiet", publishedDay: -1, views: 40),
        video("no-capture", publishedDay: -2, views: nil),
        video("mid-tie", publishedDay: -10, views: 40),
    ]

    @Test func newestByPublishDate() {
        #expect(GrowthAdvice.sorted(videos, by: .newest).map(\.id) == ["new-quiet", "no-capture", "mid-tie", "old-popular"])
    }

    @Test func mostViewsByLatestCaptureTiesNewestFirstUncapturedLast() {
        #expect(GrowthAdvice.sorted(videos, by: .mostViews).map(\.id) == ["old-popular", "new-quiet", "mid-tie", "no-capture"])
    }
}

@Suite("Growth: the creator's lesson")
struct GrowthLessonTests {

    @Test func theAnswerIsSavedWordForWordAsTheCreatorsLesson() throws {
        let answer = "Two uploads a week felt sustainable, and comments picked up."
        let entry = try #require(GrowthAdvice.lesson(
            answer: "  \(answer)\n", about: insight("recommendation-consistency", .recommendation, .medium)
        ))
        #expect(entry.category == .lesson)
        #expect(entry.source == .you)
        #expect(entry.text.hasSuffix("What happened: \(answer)"))
        #expect(entry.text.contains("a steadier upload schedule"))
    }

    @Test func aBlankAnswerSavesNothing() {
        #expect(GrowthAdvice.lesson(answer: " \n ", about: insight("x", .recommendation, .high)) == nil)
    }

    @Test func theLessonNeverClaimsACause() throws {
        let entry = try #require(GrowthAdvice.lesson(answer: "Not much.", about: insight("recommendation-momentum", .recommendation, .medium)))
        for word in ["caused", "because", "led to", "resulted", "worked"] {
            #expect(!entry.text.localizedCaseInsensitiveContains(word))
        }
    }

    @Test func unknownAdviceIsNamedByItsFirstSentence() {
        let advice = insight("new", .hypothesis, .exploratory, message: "Shorter titles might help. Try a few.")
        #expect(GrowthStep.adviceName(for: advice) == "Shorter titles might help")
    }
}
