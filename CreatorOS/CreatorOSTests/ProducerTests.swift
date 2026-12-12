//
//  ProducerTests.swift
//  CreatorOSTests
//
//  The Producer's rows (due, stuck, drafted) and schedule (what's due,
//  what's next, how reminders read). Code builds all of it from real data;
//  Home, reminders and the widget read the same rules.
//

import Foundation
import Testing
@testable import CreatorOS

@Suite("Producer schedule")
struct ProducerScheduleTests {

    private let items = [
        ContentItem(id: "later", title: "Later", status: .scripted, dueDate: TestClock.days(5)),
        ContentItem(id: "overdue", title: "Overdue", status: .editing, dueDate: TestClock.days(-2)),
        ContentItem(id: "far", title: "Far", status: .idea, dueDate: TestClock.days(8)),
        ContentItem(id: "week", title: "Week", status: .filming, dueDate: TestClock.days(7)),
        ContentItem(id: "out", title: "Out", status: .published, dueDate: TestClock.days(-1)),
        ContentItem(id: "undated", title: "Undated", status: .idea),
    ]

    @Test func datedSkipsPublishedAndUndatedAndSortsSoonestFirst() {
        #expect(ProducerSchedule.dated(items).map(\.item.id) == ["overdue", "later", "week", "far"])
    }

    @Test func dueSoonLooksSevenDaysAheadAndKeepsOverdue() {
        let due = ProducerSchedule.dueSoon(items, now: TestClock.now).map(\.item.id)
        #expect(due == ["overdue", "later", "week"])
    }

    @Test func theNextVideoIsTheSoonestUnpublishedOneOverdueFirst() {
        #expect(ProducerSchedule.nextVideo(in: items)?.id == "overdue")
        #expect(ProducerSchedule.nextVideo(in: items.filter { $0.dueDate == nil || $0.status == .published }) == nil)
    }

    @Test(arguments: [
        (PipelineStatus.idea, "Due today: Video"),
        (.scripted, "Due today: Video"),
        (.filming, "Filming day: Video"),
        (.editing, "Edit due today: Video"),
    ])
    func reminderTitlesSayWhatsLeft(status: PipelineStatus, title: String) {
        #expect(ProducerSchedule.reminderTitle(for: ContentItem(id: "c", title: "Video", status: status)) == title)
    }

    @Test func reminderBodiesSayWhereATapGoes() {
        let item = ContentItem(id: "c", title: "Video", status: .editing)
        #expect(ProducerSchedule.reminderBody(for: item, hasRoom: true) == "From the Producer: still in Editing. Tap to open its room.")
        #expect(ProducerSchedule.reminderBody(for: item, hasRoom: false) == "From the Producer: still in Editing. Tap to see it in your Pipeline.")
    }

    @Test func remindersArePlannedOnlyForFutureDatesAndCarryTheirRoom() {
        let room = makeRoom(id: "r1", ideaID: "i1")
        let planned = [
            ContentItem(id: "past", title: "Past", status: .editing, dueDate: TestClock.days(-1)),
            ContentItem(id: "soon", title: "Soon", status: .filming, dueDate: TestClock.days(2), ideaId: "i1"),
            ContentItem(id: "plain", title: "Plain", status: .idea, dueDate: TestClock.days(3)),
        ]
        let plans = Reminders.plans(for: planned, rooms: [room], now: TestClock.now)

        #expect(plans.map(\.title) == ["Filming day: Soon", "Due today: Plain"])
        #expect(plans.first?.roomID == "r1")
        #expect(plans.last?.roomID == nil)
    }
}

@Suite("Producer standup rows")
struct ProducerStandupTests {

    private func rows(
        pipeline: [ContentItem] = [],
        rooms: [VideoRoom] = [],
        ideas: [Idea] = [],
        contributions: [VideoRoom.ID: [Contribution]] = [:],
        handoffs: [VideoRoom.ID: [Handoff]] = [:],
        lastVisit: Date = TestClock.days(-1)
    ) -> [StandupRow] {
        ProducerStandup.rows(
            pipeline: pipeline, rooms: rooms, ideas: ideas,
            contributions: contributions, handoffs: handoffs,
            since: lastVisit, now: TestClock.now
        )
    }

    // MARK: Due

    @Test func aDueVideoOpensItsRoomAndStatesItsDate() throws {
        let room = makeRoom(id: "r1", stage: .editing, contentItemID: "c1")
        let item = ContentItem(id: "c1", title: "Card title", status: .editing, dueDate: TestClock.days(3))
        let row = try #require(rows(pipeline: [item], rooms: [room]).first)

        #expect(row.section == .due)
        #expect(row.title == "Room r1")
        #expect(row.detail == "Editing · Due in 3 days")
        #expect(row.destination == .room(id: "r1", title: "Room r1"))
        #expect(!row.isOverdue)
        #expect(row.fact == "Due: Room r1. Editing · Due in 3 days")
    }

    @Test func anOverdueVideoIsFlagged() throws {
        let item = ContentItem(id: "c1", title: "Late", status: .filming, dueDate: TestClock.days(-2))
        let row = try #require(rows(pipeline: [item]).first)
        #expect(row.isOverdue)
        #expect(row.detail == "Filming · Overdue by 2 days")
    }

    @Test func aDueVideoWithoutARoomOffersItsIdeaOrNothing() {
        let idea = Idea(id: "i1", title: "Idea", createdAt: TestClock.now, updatedAt: TestClock.now)
        let withIdea = ContentItem(id: "c1", title: "A", status: .idea, dueDate: TestClock.days(1), ideaId: "i1")
        let bare = ContentItem(id: "c2", title: "B", status: .idea, dueDate: TestClock.days(2))
        let due = rows(pipeline: [withIdea, bare], ideas: [idea])

        #expect(due.map(\.destination) == [.idea(idea), nil])
    }

    @Test func publishedFarOffAndUndatedVideosAreNotDue() {
        let items = [
            ContentItem(id: "p", title: "P", status: .published, dueDate: TestClock.days(1)),
            ContentItem(id: "f", title: "F", status: .editing, dueDate: TestClock.days(8)),
            ContentItem(id: "u", title: "U", status: .editing),
        ]
        #expect(rows(pipeline: items).isEmpty)
    }

    // MARK: Stuck

    @Test func aRoomWithNoChangeInSevenDaysIsStuck() throws {
        let stale = makeRoom(id: "r1", stage: .scripted, updatedAt: TestClock.days(-8))
        let row = try #require(rows(rooms: [stale]).first)

        #expect(row.section == .stuck)
        #expect(row.detail == "Scripted · No change in 8 days")
        #expect(row.destination == .room(id: "r1", title: "Room r1"))
    }

    @Test func sixDaysIsNotStuckYet() {
        #expect(rows(rooms: [makeRoom(id: "r1", updatedAt: TestClock.days(-6))]).isEmpty)
    }

    @Test func aRecentContributionOrHandoffCountsAsAChange() {
        let stale = makeRoom(id: "r1", updatedAt: TestClock.days(-20))
        let recent = makeContribution(id: "k1", room: "r1", status: .accepted, createdAt: TestClock.days(-2))
        #expect(rows(rooms: [stale], contributions: ["r1": [recent]]).isEmpty)

        let handoff = Handoff(id: "h1", roomID: "r1", from: .researcher, to: .writer, target: .brief, createdAt: TestClock.days(-1))
        #expect(rows(rooms: [stale], handoffs: ["r1": [handoff]]).isEmpty)
    }

    @Test func publishedRoomsAreNeverStuckAndTheStalestComesFirst() {
        let rooms = [
            makeRoom(id: "a", stage: .idea, updatedAt: TestClock.days(-9)),
            makeRoom(id: "done", stage: .published, updatedAt: TestClock.days(-60)),
            makeRoom(id: "b", stage: .editing, updatedAt: TestClock.days(-30)),
        ]
        #expect(rows(rooms: rooms).map(\.id) == ["stuck-b", "stuck-a"])
    }

    // MARK: Drafted

    @Test func proposalsSinceTheLastVisitAreCountedByTeammate() throws {
        let room = makeRoom(id: "r1")
        let contributions = [
            makeContribution(id: "k1", room: "r1", author: .researcher, createdAt: TestClock.hours(-3, from: TestClock.now)),
            makeContribution(id: "k2", room: "r1", author: .writer, createdAt: TestClock.hours(-2, from: TestClock.now)),
            // Not counted: before the last visit, or already decided.
            makeContribution(id: "k3", room: "r1", author: .packager, createdAt: TestClock.days(-3)),
            makeContribution(id: "k4", room: "r1", author: .director, status: .accepted, createdAt: TestClock.hours(-1, from: TestClock.now)),
        ]
        let row = try #require(rows(rooms: [room], contributions: ["r1": contributions]).first { $0.section == .drafted })

        #expect(row.detail == "Writer and Researcher · 2 proposals waiting for you")
        #expect(row.destination == .room(id: "r1", title: "Room r1"))
    }

    @Test func oneProposalIsSingular() throws {
        let room = makeRoom(id: "r1")
        let fresh = makeContribution(id: "k1", room: "r1", author: .packager, createdAt: TestClock.hours(-1, from: TestClock.now))
        let row = try #require(rows(rooms: [room], contributions: ["r1": [fresh]]).first { $0.section == .drafted })
        #expect(row.detail == "Packager · 1 proposal waiting for you")
    }

    // MARK: Together

    @Test func sectionsComeInOrderDueStuckDrafted() {
        let due = ContentItem(id: "c1", title: "Due", status: .editing, dueDate: TestClock.days(1))
        let stale = makeRoom(id: "r1", updatedAt: TestClock.days(-10))
        let busy = makeRoom(id: "r2")
        let fresh = makeContribution(id: "k1", room: "r2", createdAt: TestClock.hours(-1, from: TestClock.now))

        let sections = rows(pipeline: [due], rooms: [stale, busy], contributions: ["r2": [fresh]]).map(\.section)
        #expect(sections == [.due, .stuck, .drafted])
    }

    @Test func nothingToReportMeansNoRows() {
        #expect(rows().isEmpty)
    }
}
