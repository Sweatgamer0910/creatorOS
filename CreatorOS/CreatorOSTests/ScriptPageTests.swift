//
//  ScriptPageTests.swift
//  CreatorOSTests
//
//  The script page's rules: when the save status shows, when the page
//  steps back while typing, the text style, the one next step at the end
//  of a finished script, and a word count that stays fast on long scripts.
//

import Foundation
import Testing
@testable import CreatorOS

private func script(
    _ id: String = "s1", hook: String = "Hook.", intro: String = "", body: String = "Body.", outro: String = "",
    complete: Set<ScriptSection> = [.hook, .body], ideaID: String? = nil
) -> Script {
    Script(
        id: id, title: "Script \(id)", hook: hook, intro: intro, body: body, outro: outro,
        hookComplete: complete.contains(.hook), introComplete: complete.contains(.intro),
        bodyComplete: complete.contains(.body), outroComplete: complete.contains(.outro),
        ideaId: ideaID, updatedAt: TestClock.now
    )
}

@Suite("Script page: save status")
struct ScriptPageSaveNoticeTests {

    @Test func autosaveIsQuiet() {
        #expect(ScriptPage.notice(after: .pending, showing: nil, isTyping: true) == nil)
        #expect(ScriptPage.notice(after: .saving, showing: nil, isTyping: true) == nil)
        #expect(ScriptPage.notice(after: .pending, showing: nil, isTyping: false) == nil)
    }

    @Test func aSaveWhileTypingSaysNothing() {
        #expect(ScriptPage.notice(after: .saved, showing: nil, isTyping: true) == nil)
    }

    @Test func aSaveWhenNotTypingSaysSaved() {
        // An accepted proposal, a restored version, a section marked complete.
        #expect(ScriptPage.notice(after: .saved, showing: nil, isTyping: false) == .saved)
    }

    @Test func problemsShowRightAway() {
        #expect(ScriptPage.notice(after: .needsTitle, showing: nil, isTyping: true) == .needsTitle)
        #expect(ScriptPage.notice(after: .failed("Offline"), showing: nil, isTyping: true) == .failed("Offline"))
    }

    @Test func aProblemStaysThroughRetriesWithoutFlicker() {
        let failed = ScriptPage.SaveNotice.failed("Offline")
        #expect(ScriptPage.notice(after: .pending, showing: failed, isTyping: true) == failed)
        #expect(ScriptPage.notice(after: .saving, showing: failed, isTyping: false) == failed)
        #expect(ScriptPage.notice(after: .pending, showing: .needsTitle, isTyping: true) == .needsTitle)
    }

    @Test func fixingAProblemSaysSavedEvenWhileTyping() {
        #expect(ScriptPage.notice(after: .saved, showing: .failed("Offline"), isTyping: true) == .saved)
        #expect(ScriptPage.notice(after: .saved, showing: .needsTitle, isTyping: true) == .saved)
    }

    @Test func typingAgainClearsSaved() {
        #expect(ScriptPage.notice(after: .pending, showing: .saved, isTyping: true) == nil)
    }
}

@Suite("Script page: stepping back while typing")
struct ScriptPageQuietTests {

    @Test func startsAwake() {
        #expect(ScriptPage.Quiet().isQuiet == false)
    }

    @Test func typingStepsBack() {
        var quiet = ScriptPage.Quiet()
        quiet.handle(.typed)
        #expect(quiet.isQuiet)
    }

    @Test func everythingComesBackWhenNeeded() {
        for event in [ScriptPage.Quiet.Event.selected, .toolOpened, .keyboardDismissed] {
            var quiet = ScriptPage.Quiet()
            quiet.handle(.typed)
            quiet.handle(event)
            #expect(!quiet.isQuiet, "\(event) should bring the page back")
        }
    }
}

@Suite("Script page: text style")
struct ScriptPageTextStyleTests {

    @Test func serifAndSansAreTheChoices() {
        #expect(ScriptPage.TextStyle.allCases == [.serif, .sans])
        #expect(ScriptPage.TextStyle.allCases.map(\.label) == ["Serif", "Sans"])
    }

    @Test func storedByRawValue() {
        // @AppStorage keeps the raw value; it has to read back.
        #expect(ScriptPage.TextStyle(rawValue: ScriptPage.TextStyle.sans.rawValue) == .sans)
        #expect(ScriptPage.TextStyle.storageKey == "scriptEditor.textStyle")
    }
}

@Suite("Script page: the next step at the end")
struct ScriptPageNextStepTests {

    private func room(stage: PipelineStatus, shots: [String] = []) -> VideoRoom {
        var room = makeRoom(id: "r1", stage: stage, scriptID: "s1")
        room.shotList = shots
        return room
    }

    @Test func findsTheVideoThroughItsRoom() {
        let video = ScriptPage.video(for: script(), pipeline: [], rooms: [room(stage: .scripted)], ideas: [])
        #expect(video?.room?.id == "r1")
        #expect(video?.script?.id == "s1")
    }

    @Test func noVideoForAnUnlinkedScript() {
        #expect(ScriptPage.video(for: script(), pipeline: [], rooms: [], ideas: []) == nil)
    }

    @Test func usesThePageNotTheLastSave() {
        // The loaded room's script may be older; the page's draft wins.
        let draft = script(complete: [.hook, .body])
        let video = ScriptPage.video(for: draft, pipeline: [], rooms: [room(stage: .scripted)], ideas: [])
        #expect(video?.script == draft)
    }

    @Test func nothingUntilEveryWrittenSectionIsComplete() {
        let open = script(complete: [.hook])
        let video = ScriptPage.video(for: open, pipeline: [], rooms: [room(stage: .scripted)], ideas: [])
        #expect(ScriptPage.nextStep(for: open, video: video, takeCount: 0) == nil)
    }

    @Test func nothingForAnEmptyScript() {
        let empty = script(hook: "", body: "", complete: [])
        let video = ScriptPage.video(for: empty, pipeline: [], rooms: [room(stage: .scripted)], ideas: [])
        #expect(ScriptPage.nextStep(for: empty, video: video, takeCount: 0) == nil)
    }

    @Test func finishedWithoutShotsPlansThem() {
        let done = script()
        let video = ScriptPage.video(for: done, pipeline: [], rooms: [room(stage: .scripted)], ideas: [])
        #expect(ScriptPage.nextStep(for: done, video: video, takeCount: 0) == .planShots)
    }

    @Test func finishedWithShotsStartsFilming() {
        let done = script()
        let video = ScriptPage.video(for: done, pipeline: [], rooms: [room(stage: .scripted, shots: ["Wide"])], ideas: [])
        #expect(ScriptPage.nextStep(for: done, video: video, takeCount: 0) == .startFilming)
    }

    @Test func laterStagesMoveTheVideoOn() {
        let done = script()
        let filming = ScriptPage.video(for: done, pipeline: [], rooms: [room(stage: .filming, shots: ["Wide"])], ideas: [])
        #expect(ScriptPage.nextStep(for: done, video: filming, takeCount: 2) == .moveToEditing)
        let editing = ScriptPage.video(for: done, pipeline: [], rooms: [room(stage: .editing)], ideas: [])
        #expect(ScriptPage.nextStep(for: done, video: editing, takeCount: 0) == .markPublished)
    }

    @Test func nothingOncePublished() {
        let done = script()
        let card = ContentItem(id: "c1", title: "c1", status: .published, dueDate: nil, ideaId: nil, scriptId: "s1")
        let video = ScriptPage.video(for: done, pipeline: [card], rooms: [], ideas: [])
        #expect(ScriptPage.nextStep(for: done, video: video, takeCount: 0) == nil)
    }
}

@Suite("Script page: word count")
struct ScriptPageWordCountTests {

    @Test func countsRunsOfNonWhitespace() {
        #expect(Script.wordCount(of: "") == 0)
        #expect(Script.wordCount(of: "   \n\n ") == 0)
        #expect(Script.wordCount(of: "One") == 1)
        #expect(Script.wordCount(of: "  One two\n\nthree\tfour  ") == 4)
        #expect(Script.wordCount(of: "Café — déjà vu") == 4)
        #expect(Script.wordCount(of: "Line\r\nbreak") == 2)
    }

    @Test func agreesWithSplittingOnWhitespace() {
        let samples = ["Week one felt easy.\n\nWeek two the ideas ran dry.", "a  b\u{00A0}c", "👋🏽 hi there", "x\u{2003}y"]
        for sample in samples {
            #expect(Script.wordCount(of: sample) == sample.split(whereSeparator: \.isWhitespace).count, "\(sample)")
        }
    }

    @Test func aThreeThousandWordScriptCountsQuickly() {
        let paragraph = "Week one felt easy. Week two the ideas ran dry, so I started filming whatever was in front of me."
        let body = Array(repeating: paragraph, count: 150).joined(separator: "\n\n")
        let clock = ContinuousClock()
        var total = 0
        let elapsed = clock.measure {
            // Every section, on every keystroke, many times over.
            for _ in 0..<20 { total += Script.wordCount(of: body) }
        }
        #expect(total == 3_000 * 20)
        // 20 counts of 3,000 words in well under a frame budget each.
        #expect(elapsed < .milliseconds(200))
    }
}
