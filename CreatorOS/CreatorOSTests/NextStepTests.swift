//
//  NextStepTests.swift
//  CreatorOSTests
//
//  Home's hero: which video is next, and its one real step at every
//  stage. Pure code with fixed dates.
//

import Foundation
import Testing
@testable import CreatorOS

private func script(
    _ id: String = "s1", ideaID: String? = nil,
    hook: String = "Hook.", intro: String = "Intro.", body: String = "Body.", outro: String = "Outro.",
    complete: Set<ScriptSection> = Set(ScriptSection.allCases)
) -> Script {
    Script(
        id: id, title: "Script \(id)", hook: hook, intro: intro, body: body, outro: outro,
        hookComplete: complete.contains(.hook), introComplete: complete.contains(.intro),
        bodyComplete: complete.contains(.body), outroComplete: complete.contains(.outro),
        ideaId: ideaID, updatedAt: TestClock.now
    )
}

private func room(stage: PipelineStatus, scriptID: String? = "s1", shots: [String] = []) -> VideoRoom {
    var room = makeRoom(id: "r1", stage: stage, scriptID: scriptID)
    room.shotList = shots
    return room
}

/// A video at a stage with the given script and room.
private func video(
    stage: PipelineStatus, script: Script? = nil, room: VideoRoom? = nil,
    due: Date? = nil, updatedAt: Date = TestClock.now, id: String = "v"
) -> NextStep.Video {
    NextStep.Video(
        id: id, title: "Video \(id)", stage: stage, dueDate: due, updatedAt: updatedAt,
        item: nil, room: room, script: script, idea: nil
    )
}

@Suite("Next step: one real step for every stage")
struct NextStepRuleTests {

    @Test func noScriptStartsOne() {
        #expect(NextStep.step(for: video(stage: .idea), takeCount: 0) == .startScript)
        #expect(NextStep.step(for: video(stage: .scripted, room: room(stage: .scripted, scriptID: nil)), takeCount: 0) == .startScript)
    }

    @Test func anUnfinishedScriptNamesTheFirstOpenSection() {
        let draft = script(complete: [.hook])
        let step = NextStep.step(for: video(stage: .scripted, script: draft), takeCount: 0)

        #expect(step == .finish(.intro))
        #expect(step?.title == "Finish the Intro")
    }

    @Test func anEmptyScriptStartsAtTheHook() {
        let empty = script(hook: "", intro: "", body: "", outro: "", complete: [])
        #expect(NextStep.step(for: video(stage: .idea, script: empty), takeCount: 0) == .finish(.hook))
    }

    @Test func unwrittenSectionsDontHoldTheScriptBack() {
        // FilmingBuffer's rule: every *written* section marked complete.
        let short = script(intro: "", outro: "", complete: [.hook, .body])
        #expect(NextStep.step(for: video(stage: .scripted, script: short, room: room(stage: .scripted)), takeCount: 0) == .planShots)
    }

    @Test func aFinalScriptWithoutShotsPlansThem() {
        #expect(NextStep.step(for: video(stage: .scripted, script: script(), room: room(stage: .scripted)), takeCount: 0) == .planShots)
        // No room means no shot list yet.
        #expect(NextStep.step(for: video(stage: .scripted, script: script()), takeCount: 0) == .planShots)
        #expect(NextStep.planShots.needsRoom)
    }

    @Test func readyStartsFilming() {
        let ready = room(stage: .scripted, shots: ["A-roll: intro"])
        #expect(NextStep.step(for: video(stage: .scripted, script: script(), room: ready), takeCount: 0) == .startFilming)
        // Filming with no takes yet: still Start Filming.
        let filming = room(stage: .filming, shots: ["A-roll: intro"])
        #expect(NextStep.step(for: video(stage: .filming, script: script(), room: filming), takeCount: 0) == .startFilming)
    }

    @Test func filmingWithTakesMovesToEditing() {
        let filming = room(stage: .filming, shots: ["A-roll"])
        #expect(NextStep.step(for: video(stage: .filming, script: script(), room: filming), takeCount: 2) == .moveToEditing)
        // Takes count even when the script was never marked final.
        #expect(NextStep.step(for: video(stage: .filming, script: script(complete: [])), takeCount: 1) == .moveToEditing)
    }

    @Test func takesBeforeFilmingDontSkipAhead() {
        #expect(NextStep.step(for: video(stage: .scripted), takeCount: 3) == .startScript)
    }

    @Test func editingMarksAsPublished() {
        #expect(NextStep.step(for: video(stage: .editing), takeCount: 0) == .markPublished)
    }

    @Test func publishedHasNoStep() {
        #expect(NextStep.step(for: video(stage: .published, script: script()), takeCount: 4) == nil)
    }

    @Test func everyStepHasAButtonTitle() {
        let steps: [NextStep] = [.startScript, .finish(.hook), .planShots, .startFilming, .moveToEditing, .markPublished]
        #expect(steps.map(\.title) == [
            "Start Script", "Finish the Hook", "Plan the Shots", "Start Filming", "Move to Editing", "Mark as Published",
        ])
        #expect(steps.allSatisfy { !$0.hint.isEmpty && !$0.systemImage.isEmpty })
    }
}

@Suite("Next step: which video")
struct NextStepPickTests {

    @Test func overdueComesFirst() {
        let videos = [
            video(stage: .editing, due: TestClock.days(2), id: "soon"),
            video(stage: .idea, due: TestClock.days(-1), id: "overdue"),
            video(stage: .filming, updatedAt: TestClock.days(1), id: "recent"),
        ]
        #expect(NextStep.pick(videos)?.id == "overdue")
    }

    @Test func soonestDatedBeatsRecentlyChanged() {
        let videos = [
            video(stage: .idea, updatedAt: TestClock.days(1), id: "recent"),
            video(stage: .idea, due: TestClock.days(9), id: "later"),
            video(stage: .idea, due: TestClock.days(3), id: "sooner"),
        ]
        #expect(NextStep.pick(videos)?.id == "sooner")
    }

    @Test func withNothingDatedTheMostRecentlyChangedWins() {
        let videos = [
            video(stage: .idea, updatedAt: TestClock.days(-3), id: "old"),
            video(stage: .scripted, updatedAt: TestClock.days(-1), id: "new"),
        ]
        #expect(NextStep.pick(videos)?.id == "new")
    }

    @Test func publishedVideosAreNeverPicked() {
        #expect(NextStep.pick([video(stage: .published, due: TestClock.days(-1))]) == nil)
        #expect(NextStep.pick([]) == nil)
    }

    @Test func cardsRoomsAndIdeasBecomeOneVideoEach() {
        let idea = Idea(id: "i1", title: "Idea", createdAt: TestClock.days(-5), updatedAt: TestClock.days(-5))
        let loose = Idea(id: "i2", title: "Loose idea", createdAt: TestClock.days(-2), updatedAt: TestClock.days(-2))
        let card = ContentItem(id: "c1", title: "Card", status: .scripted, ideaId: "i1", updatedAt: TestClock.days(-4))
        let linked = makeRoom(id: "r1", stage: .scripted, ideaID: "i1", updatedAt: TestClock.days(-1))
        let roomOnly = makeRoom(id: "r2", stage: .filming)
        let published = ContentItem(id: "c2", title: "Out", status: .published)
        let draft = script("s1", ideaID: "i1")

        let videos = NextStep.videos(
            pipeline: [card, published], rooms: [linked, roomOnly], scripts: [draft], ideas: [idea, loose]
        )

        #expect(videos.map(\.id).sorted() == ["c1", "i2", "r2"])
        let cardVideo = videos.first { $0.id == "c1" }
        #expect(cardVideo?.room?.id == "r1")
        #expect(cardVideo?.script?.id == "s1")
        // The latest of card (-4 days), room (-1) and script (now).
        #expect(cardVideo?.updatedAt == TestClock.now)
        #expect(cardVideo?.title == "Room r1")
        #expect(cardVideo?.destination == .room(id: "r1", title: "Room r1"))
        #expect(videos.first { $0.id == "i2" }?.destination == .idea(loose))
    }
}
