//
//  PipelineScheduleTests.swift
//  CreatorOSTests
//
//  The Pipeline (prompt 55): the Schedule's groups around midnight, week
//  boundaries (both week starts), the year's end and a clock change; the
//  stage counts; what a card is missing; paging near an edge; and moving
//  with Undo and removing a card, here, offline and against the server.
//

import Foundation
import Testing
@testable import CreatorOS

/// A fixed calendar, so the tests don't depend on where they run.
private func calendar(firstWeekday: Int) -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/Chicago")!
    calendar.firstWeekday = firstWeekday
    return calendar
}

private let mondayFirst = calendar(firstWeekday: 2)
private let sundayFirst = calendar(firstWeekday: 1)

private func at(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12, _ minute: Int = 0, _ second: Int = 0,
                in calendar: Calendar = mondayFirst) -> Date {
    calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute, second: second))!
}

private func group(_ due: Date?, now: Date, _ calendar: Calendar = mondayFirst) -> PipelineSchedule.Group {
    PipelineSchedule.group(for: due, now: now, calendar: calendar)
}

private func card(_ id: String, _ status: PipelineStatus = .idea, due: Date? = nil, title: String? = nil) -> ContentItem {
    ContentItem(id: id, title: title ?? id, status: status, dueDate: due, ideaId: nil, scriptId: nil)
}

@Suite("Pipeline: Schedule around midnight")
struct ScheduleMidnightTests {

    @Test func aMinuteAfterMidnightYesterdayIsOverdue() {
        let now = at(2026, 12, 23, 0, 0, 30)
        #expect(group(at(2026, 12, 22, 23, 59), now: now) == .overdue)
        #expect(group(at(2026, 12, 22), now: now) == .overdue)
        #expect(group(at(2026, 12, 23, 0, 0), now: now) == .thisWeek)
    }

    @Test func aSecondBeforeMidnightTodayIsntOverdueYet() {
        let due = at(2026, 12, 22)
        #expect(group(due, now: at(2026, 12, 22, 23, 59, 59)) == .thisWeek)
        #expect(group(due, now: at(2026, 12, 23, 0, 0, 0)) == .overdue)
    }

    @Test func todayIsNeverOverdueAtAnyHour() {
        // Stored at noon, looked at late in the evening.
        #expect(group(at(2026, 12, 23), now: at(2026, 12, 23, 23, 59)) == .thisWeek)
    }

    @Test func noDateIsItsOwnGroup() {
        #expect(group(nil, now: at(2026, 12, 23)) == .noDate)
    }
}

@Suite("Pipeline: Schedule around week boundaries")
struct ScheduleWeekTests {

    // Wednesday, December 23, 2026.
    private let wednesday = at(2026, 12, 23, 10)

    @Test func weeksStartingMonday() {
        // This week runs to the end of Sunday the 27th.
        #expect(group(at(2026, 12, 27, 23, 59), now: wednesday) == .thisWeek)
        #expect(group(at(2026, 12, 28, 0, 0), now: wednesday) == .nextWeek)
        // Next week crosses the new year, to the end of Sunday, January 3.
        #expect(group(at(2027, 1, 3, 23, 59), now: wednesday) == .nextWeek)
        #expect(group(at(2027, 1, 4, 0, 0), now: wednesday) == .later)
    }

    @Test func weeksStartingSunday() {
        let now = at(2026, 12, 23, 10, in: sundayFirst)
        // This week ends with Saturday the 26th.
        #expect(group(at(2026, 12, 26, in: sundayFirst), now: now, sundayFirst) == .thisWeek)
        #expect(group(at(2026, 12, 27, in: sundayFirst), now: now, sundayFirst) == .nextWeek)
        #expect(group(at(2027, 1, 2, in: sundayFirst), now: now, sundayFirst) == .nextWeek)
        #expect(group(at(2027, 1, 3, in: sundayFirst), now: now, sundayFirst) == .later)
    }

    @Test func lateOnTheWeeksLastDayTomorrowIsNextWeek() {
        #expect(group(at(2026, 12, 28), now: at(2026, 12, 27, 23, 30)) == .nextWeek)
        #expect(group(at(2026, 12, 27, in: sundayFirst), now: at(2026, 12, 26, 23, 30, in: sundayFirst), sundayFirst) == .nextWeek)
    }

    @Test func aWeekWithTheClockChangeKeepsItsDays() {
        // Clocks go forward on Sunday, March 8, 2026, in Chicago.
        let friday = at(2026, 3, 6, 10)
        #expect(group(at(2026, 3, 8), now: friday) == .thisWeek)
        #expect(group(at(2026, 3, 9), now: friday) == .nextWeek)
    }
}

@Suite("Pipeline: Schedule sections")
struct ScheduleSectionTests {

    @Test func groupsInOrderSoonestFirstPublishedLeftOut() {
        let now = at(2026, 12, 23, 10)
        let items = [
            card("later", due: at(2027, 2, 1)),
            card("none-b", title: "Beta"),
            card("week-2", due: at(2026, 12, 26)),
            card("over", .filming, due: at(2026, 12, 20)),
            card("week-1", .scripted, due: at(2026, 12, 24)),
            card("none-a", title: "Alpha"),
            card("out", .published, due: at(2026, 12, 21)),
        ]
        let sections = PipelineSchedule.sections(items, now: now, calendar: mondayFirst)
        // Next Week has nothing, so it's left out.
        #expect(sections.map(\.group) == [.overdue, .thisWeek, .later, .noDate])
        #expect(sections.map { $0.items.map(\.id) } == [["over"], ["week-1", "week-2"], ["later"], ["none-a", "none-b"]])
    }

    @Test func onlyPublishedMeansNothingToSchedule() {
        #expect(PipelineSchedule.sections([card("out", .published, due: .now)]).isEmpty)
    }
}

@Suite("Pipeline: counts, missing words and edge paging")
struct PipelineRuleTests {

    @Test func everyStageIsCountedEvenEmptyOnes() {
        let counts = PipelineSchedule.counts([card("a"), card("b"), card("c", .editing)])
        #expect(counts.count == 5)
        #expect(counts[.idea] == 2)
        #expect(counts[.editing] == 1)
        #expect(counts[.published] == 0)
    }

    @Test func whatsMissingInAFewWords() {
        #expect(PipelineSchedule.missing(.startScript) == "Needs a script")
        #expect(PipelineSchedule.missing(.finish(.intro)) == "Needs an intro")
        #expect(PipelineSchedule.missing(.finish(.hook)) == "Needs a hook")
        #expect(PipelineSchedule.missing(.planShots) == "Needs a shot list")
        #expect(PipelineSchedule.missing(.markPublished) == "Ready to publish")
        #expect(PipelineSchedule.missing(nil) == nil)
    }

    @Test func nearAnEdgeThePageMovesThatWay() {
        let page = { (x: Double) in
            PipelineSchedule.pageTarget(over: .filming, x: x, width: 300, current: .filming, edge: 56)
        }
        #expect(page(20) == .scripted)
        #expect(page(290) == .editing)
        #expect(page(150) == nil)
    }

    @Test func overThePeekingColumnThatColumn() {
        #expect(PipelineSchedule.pageTarget(over: .scripted, x: 10, width: 300, current: .idea, edge: 56) == .scripted)
    }

    @Test func theEndsDontPagePastThemselves() {
        #expect(PipelineSchedule.pageTarget(over: .idea, x: 5, width: 300, current: .idea, edge: 56) == nil)
        #expect(PipelineSchedule.pageTarget(over: .published, x: 295, width: 300, current: .published, edge: 56) == nil)
    }
}

@MainActor
@Suite("Pipeline: move, undo and remove")
struct PipelineModelTests {

    @Test func aMoveCanBeUndone() async throws {
        let api = MockCreatorAPI(latency: .zero)
        let model = PipelineModel(api: api)
        await model.load()
        await model.move("c2", to: .scripted)
        #expect(model.recentMove == .init(id: "c2", title: "Studio tour", from: .idea, to: .scripted))
        #expect(model.recentMove?.message == "“Studio tour” moved to Scripted.")

        await model.undoMove()
        #expect(model.item(id: "c2")?.status == .idea)
        #expect(try await api.listPipeline().first { $0.id == "c2" }?.status == .idea)
        // Undoing isn't itself offered for undo.
        #expect(model.recentMove == nil)
    }

    @Test func countsFollowAMove() async {
        let model = PipelineModel(api: MockCreatorAPI(latency: .zero))
        await model.load()
        let before = model.counts
        await model.move("c2", to: .filming)
        #expect(model.counts[.idea] == (before[.idea] ?? 0) - 1)
        #expect(model.counts[.filming] == (before[.filming] ?? 0) + 1)
    }

    @Test func aCardSaysWhatItsMissing() async throws {
        let model = PipelineModel(api: MockCreatorAPI(latency: .zero))
        await model.load()
        let editing = try #require(model.item(id: "c3"))
        #expect(model.missing(for: editing, takeCount: { _ in 0 }) == "Ready to publish")
    }

    @Test func removingKeepsTheIdeaScriptAndRoom() async throws {
        let api = MockCreatorAPI(latency: .zero)
        let model = PipelineModel(api: api)
        await model.load()
        await model.remove("c1")

        #expect(model.item(id: "c1") == nil)
        #expect(try await api.listPipeline().contains { $0.id == "c1" } == false)
        #expect(try await api.listIdeas().contains { $0.id == "i1" })
        #expect(try await api.listScripts().contains { $0.id == "s1" })
        let room = try await api.listRooms().first { $0.id == "r1" }
        #expect(room != nil && room?.contentItemID == nil)
    }

    @Test func aFailedRemoveBringsTheCardBack() async throws {
        let api = MockCreatorAPI(latency: .zero)
        let model = PipelineModel(api: api)
        await model.load()
        // Gone from the server already: the delete fails here.
        try await api.deleteContentItem(id: "c2")
        await model.remove("c2")
        #expect(model.item(id: "c2") != nil)
        #expect(model.errorMessage != nil)
    }
}

@MainActor
@Suite("Pipeline: remove offline and live")
struct PipelineRemoveSyncTests {

    @Test func anOfflineRemoveIsQueuedThenSent() async throws {
        let server = SwitchableRemote()
        let store = LocalStore(owner: .account, location: .inMemory)
        let api = CachedCreatorAPI(store: store, remote: server, passthrough: server)
        _ = try await api.listPipeline()
        _ = try await api.listRooms()
        await server.setOnline(false)

        try await api.deleteContentItem(id: "c1")
        #expect(try await api.listPipeline().contains { $0.id == "c1" } == false)
        #expect(store.isPending(.contentItem, id: "c1"))
        // The room stays, without the link.
        #expect(try await api.listRooms().first { $0.id == "r1" }?.contentItemID == nil)

        await server.setOnline(true)
        await api.sync()

        #expect(server.log.all.contains("deleteContentItem"))
        #expect(try await server.base.listPipeline().contains { $0.id == "c1" } == false)
        #expect(try await server.base.listRooms().contains { $0.id == "r1" })
        #expect(try await server.base.listIdeas().contains { $0.id == "i1" })
        #expect(store.pendingRecords().isEmpty)
    }

    @Test func liveRemoveSendsDeleteAndAcceptsA204() async throws {
        let server = StubServer(["DELETE /api/v1/pipeline/c1": .json(204, "")])
        try await server.api().deleteContentItem(id: "c1")
        #expect(server.requests.first?.method == "DELETE")
        #expect(server.requests.map(\.path) == ["/api/v1/pipeline/c1"])
    }
}
