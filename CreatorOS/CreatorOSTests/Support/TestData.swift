//
//  TestData.swift
//  CreatorOSTests
//
//  Small builders with fixed dates, so tests never depend on when they run.
//

import Foundation
@testable import CreatorOS

enum TestClock {
    /// Noon, so adding or removing whole days never crosses midnight.
    static let now: Date = {
        var components = DateComponents(year: 2026, month: 12, day: 12, hour: 12)
        components.calendar = .current
        return components.date!
    }()

    static func days(_ days: Int, from date: Date = now) -> Date {
        Calendar.current.date(byAdding: .day, value: days, to: date)!
    }

    static func hours(_ hours: Int, from date: Date) -> Date {
        Calendar.current.date(byAdding: .hour, value: hours, to: date)!
    }
}

func makeRoom(
    id: String,
    stage: PipelineStatus = .filming,
    ideaID: Idea.ID? = nil,
    scriptID: Script.ID? = nil,
    contentItemID: ContentItem.ID? = nil,
    updatedAt: Date = TestClock.now
) -> VideoRoom {
    VideoRoom(
        id: id, title: "Room \(id)", stage: stage,
        ideaID: ideaID, scriptID: scriptID, contentItemID: contentItemID,
        brief: "", titleOptions: [], shotList: [],
        createdAt: TestClock.days(-30), updatedAt: updatedAt
    )
}

func makeContribution(
    id: String,
    room: VideoRoom.ID,
    author: Teammate = .writer,
    status: ContributionStatus = .proposed,
    createdAt: Date
) -> Contribution {
    Contribution(
        id: id, roomID: room, author: author, kind: .recommendation, confidence: .medium,
        evidence: ["Channel Memory"], body: "A proposal", target: .brief,
        status: status, createdAt: createdAt
    )
}

/// One new video and up to three earlier ones, each captured a day after
/// publishing and again at day 7 (the comparison window).
///
///   video       published   day-7 views   day-7 likes   comments
///   latest      10 days ago     900            50          never
///   p1          20 days ago     600            30          never
///   p2          30 days ago     700            40          never
///   p3          40 days ago     800          hidden        never
struct AnalystFixture {

    static func video(id: String, publishedDaysAgo: Int, dayOneViews: Int, daySevenViews: Int, likes: Int?) -> PublishedVideo {
        let published = TestClock.days(-publishedDaysAgo)
        return PublishedVideo(
            id: id, title: "Video \(id)", publishedAt: published,
            captures: [
                VideoCapture(capturedAt: TestClock.days(1, from: published), viewCount: dayOneViews),
                // An hour into day 7: inside the window.
                VideoCapture(
                    capturedAt: TestClock.hours(1, from: TestClock.days(7, from: published)),
                    viewCount: daySevenViews, likeCount: likes
                ),
            ]
        )
    }

    let latest = Self.video(id: "latest", publishedDaysAgo: 10, dayOneViews: 300, daySevenViews: 900, likes: 50)
    let previous = [
        Self.video(id: "p1", publishedDaysAgo: 20, dayOneViews: 200, daySevenViews: 600, likes: 30),
        Self.video(id: "p2", publishedDaysAgo: 30, dayOneViews: 250, daySevenViews: 700, likes: 40),
        Self.video(id: "p3", publishedDaysAgo: 40, dayOneViews: 260, daySevenViews: 800, likes: nil),
    ]

    var all: [PublishedVideo] { [latest] + previous }

    var context: AnalystContext {
        AnalystContext.make(for: latest, among: all, memory: [])
    }

    func context(withPrevious count: Int) -> AnalystContext {
        AnalystContext.make(for: latest, among: [latest] + previous.prefix(count), memory: [])
    }
}
