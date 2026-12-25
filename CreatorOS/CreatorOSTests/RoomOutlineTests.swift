//
//  RoomOutlineTests.swift
//  CreatorOSTests
//
//  The Video Room in outline (prompt 56): each section's status from real
//  data, which section the stage opens, who is waiting on the creator,
//  the room's next step at every stage, and the activity's "new" dot.
//

import Foundation
import Testing
@testable import CreatorOS

private func script(
    hook: String = "Hook.", intro: String = "Intro.", body: String = "Body.", outro: String = "Outro.",
    complete: Set<ScriptSection> = []
) -> Script {
    Script(
        id: "s1", title: "Script", hook: hook, intro: intro, body: body, outro: outro,
        hookComplete: complete.contains(.hook), introComplete: complete.contains(.intro),
        bodyComplete: complete.contains(.body), outroComplete: complete.contains(.outro),
        ideaId: nil, updatedAt: TestClock.now
    )
}

private func proposal(
    _ id: String, _ target: ContributionTarget, by author: Teammate, status: ContributionStatus = .proposed
) -> Contribution {
    Contribution(
        id: id, roomID: "r1", author: author, kind: .recommendation, confidence: .medium,
        evidence: ["Channel Memory"], body: "Proposal \(id)", target: target,
        status: status, createdAt: TestClock.now
    )
}

private func facts(
    _ room: VideoRoom = makeRoom(id: "r1"), script: Script? = nil, takes: Int = 0, proposals: [Contribution] = []
) -> RoomOutline.Facts {
    RoomOutline.Facts(room: room, script: script, takeCount: takes, proposals: proposals)
}

private func status(_ section: RoomSection, _ facts: RoomOutline.Facts) -> String {
    RoomOutline.status(of: section, facts).text
}

@Suite("Room: section statuses")
struct RoomStatusTests {

    @Test func briefAcceptedWaitingOrNotYet() {
        var room = makeRoom(id: "r1")
        #expect(status(.brief, facts(room)) == "Not yet")
        #expect(status(.brief, facts(room, proposals: [proposal("p1", .brief, by: .researcher)])) == "1 to review")
        room.brief = "What it promises."
        let accepted = RoomOutline.status(of: .brief, facts(room))
        #expect(accepted.text == "Accepted")
        #expect(accepted.isDone)
        // Whitespace isn't a brief.
        room.brief = "  \n"
        #expect(status(.brief, facts(room)) == "Not yet")
    }

    @Test func scriptCountsCompleteSections() {
        #expect(status(.script, facts()) == "Not started")
        #expect(status(.script, facts(script: script(hook: "", intro: "", body: "", outro: ""))) == "Not written yet")
        #expect(status(.script, facts(script: script(complete: [.hook, .intro, .body]))) == "3 of 4 sections")
        #expect(status(.script, facts(script: script(complete: []))) == "0 of 4 sections")
        let final = RoomOutline.status(of: .script, facts(script: script(complete: Set(ScriptSection.allCases))))
        #expect(final.text == "Final")
        #expect(final.isDone)
    }

    @Test func aScriptWithEveryWrittenSectionCompleteIsFinal() {
        // The outro is empty; FilmingBuffer counts that script as final too.
        let threeWritten = script(outro: "", complete: [.hook, .intro, .body])
        #expect(status(.script, facts(script: threeWritten)) == "Final")
    }

    @Test func packagingCountsKeptTitlesAndTheThumbnailBrief() {
        var room = makeRoom(id: "r1")
        #expect(status(.packaging, facts(room)) == "No titles yet")
        room.titleOptions = ["One", "Two"]
        #expect(status(.packaging, facts(room)) == "2 titles kept")
        room.titleOptions = ["One"]
        #expect(status(.packaging, facts(room)) == "1 title kept")
        room.thumbnailBrief = "A face, surprised."
        #expect(status(.packaging, facts(room)) == "1 title kept · thumbnail brief")
        room.titleOptions = []
        #expect(status(.packaging, facts(room)) == "Thumbnail brief")
    }

    @Test func shotsTakesAndNotesAreCounted() {
        var room = makeRoom(id: "r1")
        #expect(status(.shots, facts(room)) == "No shots yet")
        room.shotList = Array(repeating: "A-roll: desk", count: 8) + ["  "]
        #expect(status(.shots, facts(room)) == "8 shots")
        room.shotList = ["A-roll: desk"]
        #expect(status(.shots, facts(room)) == "1 shot")

        #expect(status(.takes, facts(takes: 0)) == "None yet")
        #expect(status(.takes, facts(takes: 1)) == "1 take")
        #expect(status(.takes, facts(takes: 3)) == "3 takes")

        #expect(status(.notes, facts(room)) == "None yet")
        room.researchNotes = [
            ResearchNote(text: "One", addedAt: TestClock.now),
            ResearchNote(text: "Two", addedAt: TestClock.now),
        ]
        #expect(status(.notes, facts(room)) == "2 notes")
    }
}

@Suite("Room: the stage's section and who's waiting")
struct RoomOpeningTests {

    @Test func eachStageOpensItsSection() {
        #expect(RoomOutline.section(for: .idea, takeCount: 0) == .brief)
        #expect(RoomOutline.section(for: .scripted, takeCount: 0) == .script)
        #expect(RoomOutline.section(for: .filming, takeCount: 0) == .shots)
        #expect(RoomOutline.section(for: .filming, takeCount: 2) == .takes)
        #expect(RoomOutline.section(for: .editing, takeCount: 2) == .packaging)
        #expect(RoomOutline.section(for: .published, takeCount: 2) == nil)
    }

    @Test func theWaitingLineNamesTheTeammateAndCounts() {
        let titles = (1...5).map { proposal("t\($0)", .titleOptions, by: .packager) }
        let waiting = RoomOutline.waiting(titles, current: nil)
        #expect(waiting?.text == "The Packager has 5 titles for you")
        #expect(waiting?.target == .titleOptions)

        #expect(RoomOutline.waiting([proposal("b", .brief, by: .researcher)], current: nil)?.text
            == "The Researcher has a brief for you")
        #expect(RoomOutline.waiting([proposal("s", .shotList, by: .director)], current: nil)?.text
            == "The Director has a shot list for you")
        #expect(RoomOutline.waiting([proposal("th", .thumbnail, by: .packager)], current: nil)?.text
            == "The Packager has a thumbnail brief for you")
    }

    @Test func theCurrentSectionsDecisionComesFirst() {
        let open = [proposal("b", .brief, by: .researcher), proposal("s", .shotList, by: .director)]
        #expect(RoomOutline.waiting(open, current: nil)?.target == .brief)
        #expect(RoomOutline.waiting(open, current: .shots)?.target == .shotList)
        #expect(RoomOutline.waiting(open, current: .script)?.target == .brief)
    }

    @Test func decidedProposalsAndReportsDontWait() {
        let none = [
            proposal("a", .brief, by: .researcher, status: .accepted),
            proposal("d", .titleOptions, by: .packager, status: .dismissed),
            // Reports and the Writer's script drafts live elsewhere.
            proposal("n", .researchNotes, by: .researcher),
            proposal("k", .takes, by: .director),
            proposal("w", .script(.intro), by: .writer),
        ]
        #expect(RoomOutline.waiting(none, current: nil) == nil)
    }
}

@Suite("Room: next step and activity")
struct RoomNextStepTests {

    private func step(_ room: VideoRoom, script: Script?, takes: Int = 0) -> NextStep? {
        NextStep.step(for: RoomOutline.video(room: room, card: nil, script: script), takeCount: takes)
    }

    @Test func theNextStepAtEveryStage() {
        let final = script(complete: Set(ScriptSection.allCases))
        var room = makeRoom(id: "r1", stage: .idea)
        #expect(step(room, script: nil) == .startScript)
        room.stage = .scripted
        #expect(step(room, script: script(complete: [.hook])) == .finish(.intro))
        #expect(step(room, script: final) == .planShots)
        room.stage = .filming
        room.shotList = ["A-roll: desk"]
        #expect(step(room, script: final) == .startFilming)
        #expect(step(room, script: final, takes: 1) == .moveToEditing)
        room.stage = .editing
        #expect(step(room, script: final) == .markPublished)
        room.stage = .published
        #expect(step(room, script: final) == nil)
    }

    @Test func theRoomsVideoTakesTheCardsDate() {
        let due = TestClock.days(3)
        let card = ContentItem(id: "c1", title: "Card", status: .idea, dueDate: due, ideaId: nil, scriptId: nil)
        let video = RoomOutline.video(room: makeRoom(id: "r1", stage: .filming), card: card, script: nil)
        #expect(video.dueDate == due)
        // The room's stage, which moves with the card.
        #expect(video.stage == .filming)
    }

    @Test func newActivityIsAnythingAfterTheLastLook() {
        let seen = TestClock.now
        #expect(RoomOutline.hasNewActivity(latest: nil, seen: nil) == false)
        #expect(RoomOutline.hasNewActivity(latest: seen, seen: nil))
        #expect(RoomOutline.hasNewActivity(latest: seen, seen: seen) == false)
        #expect(RoomOutline.hasNewActivity(latest: TestClock.hours(1, from: seen), seen: seen))
    }
}

@MainActor
@Suite("Room: the model reads its outline from the room")
struct RoomOutlineModelTests {

    private func model(defaults: UserDefaults) -> RoomResearchModel {
        RoomResearchModel(
            idea: SampleData.ideas[0], api: MockCreatorAPI(latency: .zero),
            engine: MockTeamEngine(wordDelay: .zero), desk: TeamDesk(),
            activitySeen: RoomActivitySeen(defaults: defaults)
        )
    }

    private func freshDefaults() -> UserDefaults {
        let name = "RoomOutlineTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test func statusesComeFromTheLoadedRoom() async throws {
        let model = model(defaults: freshDefaults())
        await model.load()
        let facts = try #require(model.facts(takeCount: 0))
        #expect(RoomOutline.status(of: .brief, facts).text == "Accepted")
        #expect(RoomOutline.status(of: .packaging, facts).text == "\(facts.room.titleOptions.count) titles kept")
        #expect(RoomOutline.status(of: .shots, facts).text == "\(facts.room.shotList.count) shots")
        #expect(model.currentSection(takeCount: 0) == .shots)
        #expect(model.nextStep(takeCount: 0) != nil)
    }

    @Test func openingTheActivityClearsTheDotAndItStaysCleared() async {
        let defaults = freshDefaults()
        let first = model(defaults: defaults)
        await first.load()
        #expect(!first.activity.isEmpty)
        #expect(first.hasNewActivity)
        first.markActivitySeen()
        #expect(first.hasNewActivity == false)

        // Next time the room opens, it remembers.
        let again = model(defaults: defaults)
        await again.load()
        #expect(again.hasNewActivity == false)
    }

    @Test func aSkippedProposalLeavesTheWaitingLineAtOnce() async throws {
        let model = model(defaults: freshDefaults())
        await model.load()
        let waiting = try #require(model.waiting(takeCount: 0))
        let proposals = model.proposals(for: waiting.target)
        for proposal in proposals { model.skip(proposal) }
        // Each skip makes the one before final; the last waits out its Undo.
        #expect(model.proposals(for: waiting.target).isEmpty)
        model.undoSkip()
        #expect(model.proposals(for: waiting.target).count == 1)
    }
}
