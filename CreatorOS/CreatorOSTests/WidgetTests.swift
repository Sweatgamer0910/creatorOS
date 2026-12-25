//
//  WidgetTests.swift
//  CreatorOSTests
//
//  The widgets' rules (prompt 60): due dates in words, the links into the
//  app and back out of a URL, where a tap goes, and the snapshot showing
//  what Home shows (the same hero, next step and ready-to-film count).
//

import Foundation
import Testing
@testable import CreatorOS

private func script(_ id: String, complete: Bool) -> Script {
    Script(
        id: id, title: "Script \(id)", hook: "Hook.", intro: "", body: "Body.", outro: "",
        hookComplete: complete, introComplete: complete, bodyComplete: complete, outroComplete: complete,
        ideaId: nil, updatedAt: TestClock.now
    )
}

private func video(roomID: String? = "r1", ideaID: String? = nil) -> WidgetSnapshot.Video {
    WidgetSnapshot.Video(
        title: "A video", stage: .scripted, dueDate: nil, nextStep: nil, nextStepSymbol: nil,
        roomID: roomID, ideaID: ideaID
    )
}

@Suite("Widget due dates")
struct WidgetDueTests {

    @Test(arguments: [
        (0, "Due today"),
        (1, "Due tomorrow"),
        (5, "Due in 5 days"),
        (-1, "1 day overdue"),
        (-3, "3 days overdue"),
    ])
    func dueInWords(days: Int, expected: String) {
        #expect(WidgetDue.text(TestClock.days(days), now: TestClock.now) == expected)
    }

    @Test func undatedSaysSo() {
        #expect(WidgetDue.text(nil, now: TestClock.now) == "No due date")
        #expect(!WidgetDue.isOverdue(nil, now: TestClock.now))
    }

    @Test func onlyPastDaysAreOverdue() {
        #expect(WidgetDue.isOverdue(TestClock.days(-1), now: TestClock.now))
        #expect(!WidgetDue.isOverdue(TestClock.days(0), now: TestClock.now))
    }

    @Test func inlineLeadsWithTheDateAndDropsItWhenUndated() {
        let dated = WidgetSnapshot.Video(
            title: "Mic test", stage: .filming, dueDate: TestClock.days(1), nextStep: nil, nextStepSymbol: nil,
            roomID: nil, ideaID: nil
        )
        #expect(WidgetDue.inline(dated, now: TestClock.now) == "Due tomorrow · Mic test")
        #expect(WidgetDue.inline(video(), now: TestClock.now) == "A video")
        #expect(WidgetDue.inline(nil, now: TestClock.now) == "Nothing in progress")
    }
}

@Suite("Widget links")
struct WidgetLinkTests {

    @Test(arguments: [
        WidgetLink.Destination.room(id: "r1", title: "Budget mics & more?"),
        .idea(id: "i9"),
        .capture,
        .home,
    ])
    func everyLinkReadsBack(destination: WidgetLink.Destination) {
        #expect(WidgetLink.destination(from: WidgetLink.url(destination)) == destination)
    }

    @Test func theSignInCallbackIsntAWidgetLink() throws {
        let callback = try #require(URL(string: "creatoros://auth-callback?token=t&state=s"))
        #expect(WidgetLink.destination(from: callback) == nil)
        let web = try #require(URL(string: "https://www.creatoros.onl/room/r1"))
        #expect(WidgetLink.destination(from: web) == nil)
        let noID = try #require(URL(string: "creatoros://room"))
        #expect(WidgetLink.destination(from: noID) == nil)
    }

    @Test func tappingGoesToTheRoomThenTheIdeaThenCapture() {
        let ready = WidgetSnapshot.Ready(count: 0, target: 3)
        func link(_ video: WidgetSnapshot.Video?, _ source: WidgetSnapshot.Source = .account) -> URL {
            WidgetSnapshot(video: video, ready: ready, source: source, updatedAt: TestClock.now).link
        }
        #expect(link(video()) == WidgetLink.url(.room(id: "r1", title: "A video")))
        #expect(link(video(roomID: nil, ideaID: "i1")) == WidgetLink.url(.idea(id: "i1")))
        #expect(link(nil) == WidgetLink.url(.capture))
        // The gallery's sample isn't a real video.
        #expect(link(video(), .sample) == WidgetLink.url(.home))
    }

    @Test func onlyShownContentCountsAsAChange() {
        let ready = WidgetSnapshot.Ready(count: 1, target: 3)
        let a = WidgetSnapshot(video: video(), ready: ready, source: .account, updatedAt: TestClock.now)
        var b = a
        b.updatedAt = TestClock.days(1)
        #expect(a.hasSameContent(as: b))
        b.ready = .init(count: 2, target: 3)
        #expect(!a.hasSameContent(as: b))
    }
}

@Suite("Widget snapshot")
struct WidgetSnapshotTests {

    /// A dated card whose room still needs shots, and a second room that's
    /// ready to film but has no card.
    private var rooms: [VideoRoom] {
        var ready = makeRoom(id: "r2", stage: .scripted, scriptID: "s2")
        ready.shotList = ["A-roll: intro"]
        return [makeRoom(id: "r1", stage: .scripted, scriptID: "s1", contentItemID: "c1"), ready]
    }

    private let scripts = [script("s1", complete: true), script("s2", complete: true)]

    @Test func showsHomesHeroWithItsNextStepAndTheReadyCount() throws {
        let pipeline = [ContentItem(id: "c1", title: "Card", status: .scripted, dueDate: TestClock.days(2))]
        let snapshot = WidgetSync.snapshot(
            pipeline: pipeline, rooms: rooms, scripts: scripts, ideas: [], pin: nil, target: 3,
            takeCount: { _ in 0 }, source: .account, now: TestClock.now
        )
        let video = try #require(snapshot.video)
        #expect(video.roomID == "r1")
        #expect(video.title == "Room r1")
        #expect(video.dueDate == TestClock.days(2))
        #expect(video.nextStep == "Plan the Shots")
        #expect(video.nextStepSymbol == "list.bullet.rectangle")
        #expect(snapshot.ready == .init(count: 1, target: 3))
        #expect(snapshot.source == .account)
    }

    @Test func aFilmedVideosNextStepIsEditing() {
        let pipeline = [ContentItem(id: "c1", title: "Card", status: .filming, dueDate: TestClock.days(1))]
        let snapshot = WidgetSync.snapshot(
            pipeline: pipeline, rooms: rooms, scripts: scripts, ideas: [], pin: nil, target: 2,
            takeCount: { $0 == "r1" ? 2 : 0 }, source: .device, now: TestClock.now
        )
        #expect(snapshot.video?.nextStep == "Move to Editing")
        #expect(snapshot.ready.target == 2)
    }

    @Test func nothingInProgressHasNoVideo() {
        let pipeline = [ContentItem(id: "c1", title: "Done", status: .published, dueDate: nil)]
        let snapshot = WidgetSync.snapshot(
            pipeline: pipeline, rooms: [], scripts: [], ideas: [], pin: nil, target: 3,
            takeCount: { _ in 0 }, source: .account, now: TestClock.now
        )
        #expect(snapshot.video == nil)
        #expect(snapshot.ready.count == 0)
        #expect(snapshot.link == WidgetLink.url(.capture))
    }
}
