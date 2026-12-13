//
//  TakeCheckTests.swift
//  CreatorOSTests
//
//  Take Check's plain-code half: the word alignment, what it reads off
//  (skips, ad-libs, pace, pauses), the room summary's honesty, and the
//  best-take marks. No speech model: transcripts are written by hand.
//

import Foundation
import Testing
@testable import CreatorOS

/// Words said one after another, `gap` seconds apart, each `length` long.
/// A `pauseBefore` index adds silence before that word.
private func spoken(
    _ text: String, from start: TimeInterval = 0, length: TimeInterval = 0.3,
    gap: TimeInterval = 0.1, pauses: [Int: TimeInterval] = [:]
) -> [TimedWord] {
    var time = start
    return text.split(separator: " ").enumerated().map { index, word in
        time += pauses[index] ?? 0
        defer { time += length + gap }
        return TimedWord(text: String(word), start: time, end: time + length)
    }
}

private let script = [
    ScriptPassage(section: .hook, text: "Day thirty. This is the graph that made me stop."),
    ScriptPassage(section: .intro, text: "A month ago I promised a video every single day. Here is what actually happened."),
    ScriptPassage(section: .body, text: "Week one felt easy and fun.\nWeek two the ideas ran dry completely."),
    ScriptPassage(section: .outro, text: "Would I do it again? Tell me what you would try next."),
]

@Suite("Take Check alignment")
struct TakeAlignmentTests {

    @Test func wordsAreNormalizedSoSpokenAndWrittenFormsMatch() {
        #expect(TakeAlignment.words(in: "Day Thirty. It's 1,000 views!") == ["day", "30", "its", "1000", "views"])
        #expect(TakeAlignment.words(in: "Café — naïve") == ["cafe", "naive"])
        #expect(TakeAlignment.same("videos", "video"))
        #expect(!TakeAlignment.same("is", "i"))
    }

    @Test func linesAreSentencesWithinParagraphs() {
        let lines = TakeAlignment.lines(in: [script[2]])
        #expect(lines.map(\.text) == ["Week one felt easy and fun.", "Week two the ideas ran dry completely."])
    }

    @Test func alignmentFindsSkipsAndAdditions() throws {
        let steps = try #require(TakeAlignment.align(script: ["a", "b", "c", "d"], spoken: ["a", "c", "x", "d"]))
        #expect(steps == [
            .match(script: 0, spoken: 0),
            .skip(script: 1),
            .match(script: 2, spoken: 1),
            .add(spoken: 2),
            .match(script: 3, spoken: 3),
        ])
    }

    @Test func alignmentHandlesEmptySides() throws {
        #expect(try #require(TakeAlignment.align(script: [], spoken: [])).isEmpty)
        #expect(try #require(TakeAlignment.align(script: ["a"], spoken: [])) == [.skip(script: 0)])
        #expect(try #require(TakeAlignment.align(script: [], spoken: ["a"])) == [.add(spoken: 0)])
    }

    @Test func aPerfectReadHasNothingToReport() throws {
        let all = script.map(\.text).joined(separator: " ").replacing("\n", with: " ")
        let report = try #require(TakeAlignment.report(passages: script, words: spoken(all)))
        #expect(report.sectionsInTake.count == 4)
        #expect(report.skippedCount == 0)
        #expect(report.addedCount == 0)
        #expect(report.pauseCount == 0)
        #expect(report.matchedWordCount == report.sections.reduce(0) { $0 + $1.scriptWordCount })
    }

    @Test func aSkippedLineIsReportedWithWhereItWasDue() throws {
        // Reads everything but the body's second line.
        let said = "Day 30 this is the graph that made me stop a month ago I promised a video every single day here is what actually happened week one felt easy and fun would I do it again tell me what you would try next"
        let report = try #require(TakeAlignment.report(passages: script, words: spoken(said)))
        let body = try #require(report.sections.first { $0.section == .body })
        #expect(body.skipped.map(\.text) == ["Week two the ideas ran dry completely."])
        let due = try #require(body.skipped.first?.at)
        // Due right after "fun", the last word of the line before.
        let fun = try #require(spoken(said).first { $0.text == "fun" })
        #expect(due == fun.end)
        #expect(report.skippedCount == 1)
    }

    @Test func anAdLibOfThreeOrMoreWordsIsAdded() throws {
        let said = "Day 30 this is the graph that made me stop okay real talk guys a month ago I promised a video every single day here is what actually happened"
        let words = spoken(said)
        let report = try #require(TakeAlignment.report(passages: Array(script.prefix(2)), words: words))
        let added = report.sections.flatMap(\.added)
        #expect(added.count == 1)
        #expect(added.first?.text == "okay real talk guys")
        #expect(added.first?.start == words[10].start)
    }

    @Test func twoUnscriptedWordsAreJustRewording() throws {
        let said = "Day 30 this is the graph that made me stop okay so a month ago I promised a video every single day here is what actually happened"
        let report = try #require(TakeAlignment.report(passages: Array(script.prefix(2)), words: spoken(said)))
        #expect(report.addedCount == 0)
    }

    @Test func longPausesAreFoundAndShortOnesIgnored() throws {
        let said = "Day 30 this is the graph that made me stop a month ago I promised a video every single day"
        // 2.5 s before "a" (index 10), 1 s before "every" (index 16).
        let words = spoken(said, pauses: [10: 2.5, 16: 1])
        let report = try #require(TakeAlignment.report(passages: Array(script.prefix(2)), words: words))
        let pauses = report.sections.flatMap(\.pauses)
        #expect(pauses.count == 1)
        let pause = try #require(pauses.first)
        #expect(pause.start == words[9].end)
        #expect(abs(pause.duration - 2.6) < 0.001)
        #expect(pause.section == .hook)
    }

    @Test func paceIsWordsOverTimeAndShortSectionsArentTimed() throws {
        // Intro: 15 words, one every 0.4 s → 15 / ((14 × 0.4 + 0.3) / 60) ≈ 153.
        let intro = "A month ago I promised a video every single day here is what actually happened"
        let report = try #require(TakeAlignment.report(
            passages: Array(script.prefix(2)), words: spoken("Day 30 this is the graph " + intro)
        ))
        let introResult = try #require(report.sections.first { $0.section == .intro })
        #expect(introResult.wordsPerMinute == 153)
        // The hook was half read: in the take, but too short to time.
        let hook = try #require(report.sections.first { $0.section == .hook })
        #expect(hook.isInTake)
        #expect(hook.wordsPerMinute == nil)
    }

    @Test func aTakeOfOneSectionDoesntCountTheRestAsSkipped() throws {
        let report = try #require(TakeAlignment.report(
            passages: script, words: spoken("Day 30 this is the graph that made me stop")
        ))
        #expect(report.sectionsInTake.map(\.section) == [.hook])
        #expect(report.skippedCount == 0)
    }

    @Test func aWholeMiddleSectionLeftOutIsSkipped() throws {
        let said = "Day 30 this is the graph that made me stop week one felt easy and fun week two the ideas ran dry completely"
        let report = try #require(TakeAlignment.report(passages: Array(script.prefix(3)), words: spoken(said)))
        let intro = try #require(report.sections.first { $0.section == .intro })
        #expect(intro.isInTake)
        #expect(intro.skipped.count == 2)
    }

    @Test func aTakeOffScriptDoesntFollowIt() throws {
        let report = try #require(TakeAlignment.report(
            passages: script, words: spoken("completely different words about cooking pasta tonight")
        ))
        #expect(!report.followsScript)
    }

    @Test func tooLongToCompareIsNil() {
        let many = Array(repeating: "word", count: 5_000)
        #expect(TakeAlignment.align(script: many, spoken: many) == nil)
    }
}

@Suite("Take Check summary")
struct TakeCheckSummaryTests {

    private let take = FilmingTake(
        id: "t1", roomID: "r1", fileName: "t1.mov", duration: 75,
        createdAt: Date(timeIntervalSince1970: 1_800_000_000), source: .recorded
    )

    private func report() throws -> TakeReport {
        let said = "Day 30 this is the graph that made me stop okay real talk guys a month ago I promised a video every single day"
        return try #require(TakeAlignment.report(
            passages: Array(script.prefix(2)), words: spoken(said, pauses: [14: 3])
        ))
    }

    @Test func itIsAnEvidencedFactFromTheDirector() throws {
        let summary = TakeCheckSummary.contribution(report: try report(), take: take, takeNumber: 2, bestSections: [.hook])
        #expect(summary.author == .director)
        #expect(summary.kind == .fact)
        #expect(summary.confidence == .medium)
        #expect(summary.target == .takes)
        #expect(summary.roomID == "r1")
        #expect(summary.evidence.count == 2)
        // The room keeps the label: evidence is present.
        let label = Contribution.honestLabel(kind: summary.kind, confidence: summary.confidence, evidence: summary.evidence)
        #expect(label.kind == .fact)
    }

    @Test func itNeverQuotesWhatWasSaid() throws {
        let summary = TakeCheckSummary.contribution(report: try report(), take: take, takeNumber: 2, bestSections: [])
        let text = ([summary.body] + summary.evidence).joined(separator: " ").lowercased()
        #expect(!text.contains("real talk"))
        #expect(!text.contains("guys"))
        #expect(summary.body.contains("1 ad-lib at 0:04"))
    }

    @Test func itQuotesSkippedScriptLinesAndCountsTheRest() throws {
        let summary = TakeCheckSummary.contribution(report: try report(), take: take, takeNumber: 2, bestSections: [.hook, .intro])
        #expect(summary.body.hasPrefix("Take check: Take 2 (1:15)."))
        #expect(summary.body.contains("Intro:"))
        #expect(summary.body.contains("\"Here is what actually happened.\""))
        #expect(summary.body.contains("Marked best take for: Hook and Intro."))
    }

    @Test func timesAreMinutesAndSeconds() {
        #expect(TakeCheckSummary.time(0) == "0:00")
        #expect(TakeCheckSummary.time(65.4) == "1:05")
        #expect(TakeCheckSummary.time(3.9999) == "0:04")
        #expect(TakeCheckSummary.seconds(2.6) == "3 s")
        #expect(TakeCheckSummary.count(1, "long pause") == "1 long pause")
        #expect(TakeCheckSummary.count(2, "ad-lib") == "2 ad-libs")
    }

    @Test func theTargetRoundTrips() throws {
        let data = try JSONEncoder().encode(ContributionTarget.takes)
        #expect(String(decoding: data, as: UTF8.self) == "\"takes\"")
        #expect(try JSONDecoder().decode(ContributionTarget.self, from: data) == .takes)
    }
}

@Suite("Best takes")
@MainActor
struct BestTakeTests {

    private func library() throws -> (TakeLibrary, [FilmingTake]) {
        let folder = URL.temporaryDirectory.appending(path: "takes-\(UUID().uuidString)")
        let library = TakeLibrary(folder: folder)
        var takes: [FilmingTake] = []
        for room in ["r1", "r1", "r2"] {
            let movie = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).mov")
            try Data("movie".utf8).write(to: movie)
            takes.append(try library.add(movieAt: movie, to: room, duration: 10, source: .recorded))
        }
        return (library, takes)
    }

    @Test func markingATakeBestMovesTheMarkWithinTheRoomOnly() throws {
        let (library, takes) = try library()
        library.setBest(true, take: takes[0], for: .hook)
        library.setBest(true, take: takes[2], for: .hook)
        #expect(library.bestTake(for: .hook, in: "r1")?.id == takes[0].id)

        library.setBest(true, take: takes[1], for: .hook)
        #expect(library.bestTake(for: .hook, in: "r1")?.id == takes[1].id)
        #expect(library.takes(for: "r1").filter { $0.bestFor.contains(.hook) }.count == 1)
        #expect(library.bestTake(for: .hook, in: "r2")?.id == takes[2].id)

        library.setBest(false, take: takes[1], for: .hook)
        #expect(library.bestTake(for: .hook, in: "r1") == nil)
    }

    @Test func marksAndTranscriptsSurviveARelaunchAndGoWithTheTake() throws {
        let (library, takes) = try library()
        library.setBest(true, take: takes[0], for: .intro)
        let words = [TimedWord(text: "hello", start: 0, end: 0.3)]
        try library.saveTranscript(words, for: takes[0])

        let relaunched = TakeLibrary(folder: library.folder)
        #expect(relaunched.bestTake(for: .intro, in: "r1")?.id == takes[0].id)
        #expect(relaunched.transcript(for: takes[0]) == words)

        relaunched.delete(takes[0])
        #expect(relaunched.transcript(for: takes[0]) == nil)
    }

    @Test func takesSavedBeforeTakeCheckStillLoad() throws {
        let json = #"{"id":"a","roomID":"r1","fileName":"a.mov","duration":3,"createdAt":0,"source":"recorded"}"#
        let take = try JSONDecoder().decode(FilmingTake.self, from: Data(json.utf8))
        #expect(take.bestFor.isEmpty)
    }
}
