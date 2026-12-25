//
//  FilmingScreenTests.swift
//  CreatorOSTests
//
//  The screens people film themselves using (prompt 59): the countdown
//  before a take, the teleprompter easing to a stop and its time-left
//  estimate, and Take Check's timeline marks.
//

import Foundation
import Testing
@testable import CreatorOS

// MARK: - Countdown

@MainActor
@Suite("Filming: the countdown")
struct FilmingCountdownTests {

    @Test func cyclesOffThreeTen() {
        #expect(CountdownLength.off.next == .three)
        #expect(CountdownLength.three.next == .ten)
        #expect(CountdownLength.ten.next == .off)
        #expect(CountdownLength.off.shortLabel == "Off")
        #expect(CountdownLength.ten.shortLabel == "10s")
        #expect(CountdownLength.three.accessibilityLabel == "3-second countdown")
        #expect(CountdownLength(rawValue: 3) == .three)
    }

    @Test func offStartsAtOnceWithoutATick() async {
        var ticks: [Int] = []
        let countdown = FilmingCountdown(sleep: { _ in }, tick: { ticks.append($0) })
        #expect(await countdown.run(.off))
        #expect(ticks.isEmpty)
        #expect(!countdown.isCounting)
    }

    @Test func threeTicksThreeTwoOneThenStarts() async {
        var ticks: [Int] = []
        let countdown = FilmingCountdown(sleep: { _ in }, tick: { ticks.append($0) })
        #expect(await countdown.run(.three))
        #expect(ticks == [3, 2, 1])
        #expect(countdown.remaining == nil)
    }

    @Test func cancellingStopsItAndDoesNotRecord() async {
        let countdown = FilmingCountdown(sleep: { try await Task.sleep(for: $0) }, tick: { _ in })
        let run = Task { await countdown.run(.ten) }
        // Let it start counting, then press record again.
        while !countdown.isCounting { await Task.yield() }
        #expect(countdown.remaining == 10)
        countdown.cancel()
        #expect(await run.value == false)
        #expect(!countdown.isCounting)
    }
}

// MARK: - Teleprompter

@MainActor
@Suite("Teleprompter: easing and time left")
struct TeleprompterEasingTests {

    private let start = TestClock.now

    private func at(_ seconds: Double) -> Date { start.addingTimeInterval(seconds) }

    @Test func pauseCoastsHalfASecondsWorthAndStops() {
        let model = TeleprompterModel()
        model.play(at: start)
        // 2 s at 60 pt/s: 120 pt.
        model.pause(at: at(2), speed: 60, limit: 10_000, easing: 0.6)
        #expect(!model.isPlaying)
        #expect(model.isEasing)
        #expect(model.offset(at: at(2), speed: 60) == 120)
        // Speed falls to zero, so it travels v·d/2 = 18 pt more, then rests.
        let midway = model.offset(at: at(2.3), speed: 60)
        #expect(midway > 120 && midway < 138)
        #expect(abs(model.offset(at: at(2.6), speed: 60) - 138) < 0.001)
        #expect(abs(model.offset(at: at(5), speed: 60) - 138) < 0.001)
        model.settle(at: at(5))
        #expect(!model.isEasing)
        #expect(abs(model.offset(at: at(9), speed: 60) - 138) < 0.001)
    }

    @Test func itNeverCoastsPastTheEnd() {
        let model = TeleprompterModel()
        model.play(at: start)
        model.pause(at: at(2), speed: 60, limit: 125, easing: 0.6)
        #expect(model.offset(at: at(3), speed: 60) == 125)
    }

    @Test func reduceMotionStopsAtOnce() {
        let model = TeleprompterModel()
        model.play(at: start)
        model.pause(at: at(2), speed: 60, limit: 10_000, easing: 0)
        #expect(!model.isEasing)
        #expect(model.offset(at: at(3), speed: 60) == 120)
    }

    @Test func playingAgainCarriesOnFromWhereItCameToRest() {
        let model = TeleprompterModel()
        model.play(at: start)
        model.pause(at: at(2), speed: 60, limit: 10_000, easing: 0.6)
        model.play(at: at(4))
        #expect(!model.isEasing)
        #expect(abs(model.offset(at: at(5), speed: 60) - 198) < 0.001)
    }

    @Test func timeLeftIsDistanceOverSpeed() {
        #expect(TeleprompterModel.remaining(offset: 0, contentHeight: 600, speed: 60) == 10)
        #expect(TeleprompterModel.remaining(offset: 700, contentHeight: 600, speed: 60) == 0)
        #expect(TeleprompterModel.remaining(offset: 0, contentHeight: 600, speed: 0) == 0)
    }

    @Test func timeLeftSaysItIsAnEstimate() {
        #expect(TeleprompterModel.remainingLabel(83) == "About 1:25 left at this speed")
        #expect(TeleprompterModel.remainingLabel(2) == "About 0:05 left at this speed")
        #expect(TeleprompterModel.remainingLabel(0) == "At the end")
    }
}

// MARK: - Take Check timeline

@Suite("Take Check: the timeline")
struct TakeTimelineTests {

    private func section(
        _ section: ScriptSection, inTake: Bool = true, start: TimeInterval?,
        skipped: [TakeReport.SkippedLine] = [], added: [TakeReport.AddedLine] = [], pauses: [TakeReport.Pause] = []
    ) -> TakeReport.SectionResult {
        .init(
            section: section, isInTake: inTake, lineCount: 2, scriptWordCount: 10, matchedWordCount: 8,
            spokenWordCount: 9, start: start, wordsPerMinute: 140, skipped: skipped, added: added, pauses: pauses
        )
    }

    private var report: TakeReport {
        TakeReport(
            sections: [
                section(.hook, start: 0,
                        added: [.init(id: 4, section: .hook, text: "okay so", start: 6, wordCount: 2)],
                        pauses: [.init(id: 2, section: .hook, start: 3, duration: 2.4)]),
                section(.body, start: 12,
                        skipped: [
                            .init(id: 7, section: .body, text: "Week two the ideas ran dry.", at: 15),
                            .init(id: 8, section: .body, text: "No idea where.", at: nil),
                        ]),
                // Not in the take: its "skips" aren't skips and get no mark.
                section(.outro, inTake: false, start: nil,
                        skipped: [.init(id: 9, section: .outro, text: "Bye.", at: 40)]),
            ],
            spokenWordCount: 30, matchedWordCount: 25, wordsPerMinute: 140
        )
    }

    @Test func marksAreInOrderWithTheirShapes() {
        let marks = TakeTimeline.marks(from: report)
        #expect(marks.map(\.time) == [3, 6, 15])
        #expect(marks.map(\.kind) == [.pause, .added, .skipped])
        #expect(marks[0].text == "2 s of silence")
        #expect(marks[2].text == "\u{201C}Week two the ideas ran dry.\u{201D}")
        #expect(marks[2].spoken == "Skipped, 0:15: \u{201C}Week two the ideas ran dry.\u{201D}")
    }

    @Test func eachSectionsFindingsMatchItsMarks() {
        #expect(TakeTimeline.marks(in: report.sections[0]).map(\.time) == [3, 6])
        #expect(TakeTimeline.marks(in: report.sections[2]).isEmpty)
    }

    @Test func dividersAreWhereLaterSectionsStart() {
        #expect(TakeTimeline.dividers(from: report) == [12])
    }

    @Test func aTapNearAMarkGoesToTheMark() {
        let marks = TakeTimeline.marks(from: report)
        #expect(TakeTimeline.nearest(to: 5.6, in: marks, within: 1)?.time == 6)
        #expect(TakeTimeline.nearest(to: 9, in: marks, within: 1) == nil)
    }

    @Test func stepsBetweenMarks() {
        let marks = TakeTimeline.marks(from: report)
        #expect(TakeTimeline.next(after: 0, in: marks)?.time == 3)
        #expect(TakeTimeline.next(after: 3, in: marks)?.time == 6)
        #expect(TakeTimeline.next(after: 15, in: marks) == nil)
        #expect(TakeTimeline.previous(before: 15, in: marks)?.time == 6)
        #expect(TakeTimeline.previous(before: 3, in: marks) == nil)
    }

    @Test func positionsMapToTimesAndBack() {
        #expect(TakeTimeline.time(atX: 50, width: 200, duration: 40) == 10)
        #expect(TakeTimeline.time(atX: -20, width: 200, duration: 40) == 0)
        #expect(TakeTimeline.time(atX: 400, width: 200, duration: 40) == 40)
        #expect(TakeTimeline.fraction(of: 10, duration: 40) == 0.25)
        #expect(TakeTimeline.fraction(of: 10, duration: 0) == 0)
    }
}
