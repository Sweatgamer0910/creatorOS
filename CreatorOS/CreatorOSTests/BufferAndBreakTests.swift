//
//  BufferAndBreakTests.swift
//  CreatorOSTests
//
//  The filming buffer (what counts as ready to film, what's closest, the
//  Producer's nudge) and Break mode (its dates, paused reminders, held
//  standup rows). Pure code: no network, no notification center.
//

import Foundation
import Testing
@testable import CreatorOS

private func room(
    _ id: String, stage: PipelineStatus = .scripted, scriptID: String? = nil, ideaID: String? = nil,
    shots: [String] = [], updatedAt: Date = TestClock.now
) -> VideoRoom {
    var room = makeRoom(id: id, stage: stage, ideaID: ideaID, scriptID: scriptID, updatedAt: updatedAt)
    room.shotList = shots
    return room
}

private func script(
    _ id: String, ideaID: String? = nil,
    hook: String = "Hook.", body: String = "Body.", outro: String = "",
    complete: Set<ScriptSection> = [.hook, .body]
) -> Script {
    Script(
        id: id, title: "Script \(id)", hook: hook, intro: "", body: body, outro: outro,
        hookComplete: complete.contains(.hook), introComplete: complete.contains(.intro),
        bodyComplete: complete.contains(.body), outroComplete: complete.contains(.outro),
        ideaId: ideaID, updatedAt: TestClock.now
    )
}

@Suite("Filming buffer")
struct FilmingBufferTests {

    @Test func readyNeedsAFinalScriptAndAShotList() {
        let rooms = [
            room("ready", scriptID: "s1", shots: ["A-roll: intro"]),
            room("noShots", scriptID: "s1"),
            room("notFinal", scriptID: "s2", shots: ["B-roll: desk"]),
            room("noScript", shots: ["A-roll"]),
        ]
        let scripts = [script("s1"), script("s2", outro: "Bye.", complete: [.hook])]
        let status = FilmingBuffer.status(rooms: rooms, scripts: scripts, target: 3)

        #expect(status.ready.map(\.roomID) == ["ready"])
        #expect(status.readyCount == 1)
        #expect(status.isBelowTarget)
        let missing = Dictionary(uniqueKeysWithValues: status.almost.map { ($0.roomID, $0.missing) })
        #expect(missing["noShots"] == [.shotList])
        #expect(missing["notFinal"] == [.sectionsNotFinal([.body, .outro])])
        #expect(missing["noScript"] == [.script])
    }

    @Test func emptySectionsDontNeedMarkingButAnEmptyScriptIsNoScript() {
        let empty = script("e", hook: "", body: "", complete: [])
        #expect(FilmingBuffer.missing(for: room("r", shots: ["x"]), script: empty) == [.script])
        let short = script("s", body: "", complete: [.hook])
        #expect(FilmingBuffer.missing(for: room("r", shots: ["x"]), script: short).isEmpty)
    }

    @Test func blankShotLinesDontCount() {
        #expect(FilmingBuffer.missing(for: room("r", shots: ["  "]), script: script("s")) == [.shotList])
    }

    @Test func theScriptIsFoundDirectlyOrThroughTheIdea() {
        let scripts = [script("byIdea", ideaID: "i1"), script("direct")]
        #expect(FilmingBuffer.script(for: room("a", scriptID: "direct", ideaID: "i1"), in: scripts)?.id == "direct")
        #expect(FilmingBuffer.script(for: room("b", ideaID: "i1"), in: scripts)?.id == "byIdea")
        #expect(FilmingBuffer.script(for: room("c"), in: scripts) == nil)
    }

    @Test func filmedVideosAreLeftOut() {
        let rooms = [
            room("editing", stage: .editing, scriptID: "s", shots: ["x"]),
            room("published", stage: .published, scriptID: "s", shots: ["x"]),
            room("filming", stage: .filming, scriptID: "s", shots: ["x"]),
            room("idea", stage: .idea),
        ]
        let status = FilmingBuffer.status(rooms: rooms, scripts: [script("s")], target: 2)
        #expect(status.ready.map(\.roomID) == ["filming"])
        #expect(status.almost.map(\.roomID) == ["idea"])
    }

    @Test func closestHasTheLeastLeftThenAScriptThenTheNewest() {
        let rooms = [
            room("twoThings", updatedAt: TestClock.days(-1)),
            room("oneThingOld", scriptID: "s", updatedAt: TestClock.days(-5)),
            room("oneThingNew", scriptID: "s", updatedAt: TestClock.days(-2)),
            room("noScriptOnly", shots: ["x"], updatedAt: TestClock.now),
        ]
        let status = FilmingBuffer.status(rooms: rooms, scripts: [script("s")], target: 3)
        #expect(status.almost.map(\.roomID) == ["oneThingNew", "oneThingOld", "noScriptOnly", "twoThings"])
    }

    @Test func theNudgePointsForwardAndOnlyBelowTarget() {
        let rooms = [room("close", scriptID: "s"), room("done", scriptID: "s", shots: ["x"])]
        let below = FilmingBuffer.status(rooms: rooms, scripts: [script("s")], target: 3)
        #expect(FilmingBuffer.nudge(for: below) == "Finishing \u{201C}Room close\u{201D} would bring you to 2 of 3.")

        let atTarget = FilmingBuffer.status(rooms: rooms, scripts: [script("s")], target: 1)
        #expect(FilmingBuffer.nudge(for: atTarget) == nil)

        let nothing = FilmingBuffer.status(rooms: [], scripts: [], target: 2)
        #expect(FilmingBuffer.nudge(for: nothing)?.hasPrefix("When a script is marked final") == true)
    }

    @Test func noGuiltInTheWords() {
        let statuses = [
            FilmingBuffer.status(rooms: [room("a", scriptID: "s")], scripts: [script("s")], target: 5),
            FilmingBuffer.status(rooms: [], scripts: [], target: 1),
        ]
        let words = statuses.compactMap(FilmingBuffer.nudge(for:))
            + statuses.flatMap { $0.almost.map(\.needs) }
        for text in words {
            for banned in ["streak", "behind", "only", "should", "fall", "miss", "lost", "fail", "late"] {
                #expect(!text.lowercased().contains(banned), "\(banned) in: \(text)")
            }
        }
    }

    @Test func theTargetIsAtLeastOne() {
        #expect(FilmingBuffer.status(rooms: [], scripts: [], target: 0).target == 1)
    }
}

@Suite("Break mode")
@MainActor
struct BreakModeTests {

    private func freshDefaults() -> UserDefaults {
        let name = "break-\(UUID().uuidString)"
        return UserDefaults(suiteName: name)!
    }

    @Test func aBreakEndsAtMidnightOnTheReturnDay() {
        let today = Calendar.current.startOfDay(for: TestClock.now)
        #expect(BreakMode.returnDay(afterDays: 1, from: TestClock.now) == TestClock.days(1, from: today))
        #expect(BreakMode.returnDay(afterDays: 7, from: TestClock.now) == TestClock.days(7, from: today))
        #expect(BreakMode.returnDay(afterDays: 0, from: TestClock.now) == TestClock.days(1, from: today))
        #expect(BreakMode.lastDay(before: TestClock.days(7, from: today)) == TestClock.days(6, from: today))
    }

    @Test func startEndAndExpiry() {
        let defaults = freshDefaults()
        let mode = BreakMode(defaults: defaults)
        #expect(!mode.isOnBreak(now: TestClock.now))

        mode.start(days: 3, now: TestClock.now)
        #expect(mode.isOnBreak(now: TestClock.now))
        #expect(mode.isOnBreak(now: TestClock.days(2)))
        // Over on its own on the return day, with nothing written.
        #expect(!mode.isOnBreak(now: TestClock.days(3)))

        // Survives a relaunch.
        #expect(BreakMode(defaults: defaults).isOnBreak(now: TestClock.days(1)))

        mode.end()
        #expect(!mode.isOnBreak(now: TestClock.now))
        #expect(defaults.object(forKey: BreakMode.untilKey) == nil)
    }

    @Test func remindersSkipBreakDaysAndKeepLaterOnes() {
        let items = [
            ContentItem(id: "during", title: "During", status: .filming, dueDate: TestClock.days(2)),
            ContentItem(id: "returnDay", title: "Back", status: .editing, dueDate: TestClock.days(4)),
            ContentItem(id: "after", title: "After", status: .idea, dueDate: TestClock.days(9)),
        ]
        let back = BreakMode.returnDay(afterDays: 4, from: TestClock.now)
        let plans = Reminders.plans(for: items, pausedUntil: back, now: TestClock.now)
        #expect(plans.map(\.id) == [Reminders.identifierPrefix + "returnDay", Reminders.identifierPrefix + "after"])
        // No break: all three.
        #expect(Reminders.plans(for: items, now: TestClock.now).count == 3)
    }

    @Test func theStandupHoldsDueAndStuckOnABreak() {
        let rows = StandupRow.Section.allCases.map {
            StandupRow(id: $0.rawValue, section: $0, title: "T", detail: "D", destination: nil)
        }
        #expect(StandupModel.visibleRows(rows, isOnBreak: true).map(\.section) == [.drafted])
        #expect(StandupModel.visibleRows(rows, isOnBreak: false).count == 3)
    }
}
