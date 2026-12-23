//
//  RetroAndChannelTests.swift
//  CreatorOSTests
//
//  The Producer's week-after questions (which video, when, what's saved)
//  and the app without a YouTube channel (Home and the Analyst load and
//  say how to connect; everything else still has its data).
//

import Foundation
import Testing
@testable import CreatorOS

@Suite("Producer retro")
@MainActor
struct ProducerRetroTests {

    private func freshLog() -> PublishLog {
        PublishLog(defaults: UserDefaults(suiteName: "retro-\(UUID().uuidString)")!)
    }

    private func video(_ id: String, daysAgo: Int) -> ProducerRetro.Video {
        ProducerRetro.Video(id: id, title: id, publishedOn: TestClock.days(-daysAgo))
    }

    @Test func asksFromDaySevenToDayThirty() {
        #expect(ProducerRetro.due(in: [video("a", daysAgo: 6)], answered: [], now: TestClock.now) == nil)
        #expect(ProducerRetro.due(in: [video("a", daysAgo: 7)], answered: [], now: TestClock.now)?.id == "a")
        #expect(ProducerRetro.due(in: [video("a", daysAgo: 30)], answered: [], now: TestClock.now)?.id == "a")
        #expect(ProducerRetro.due(in: [video("a", daysAgo: 31)], answered: [], now: TestClock.now) == nil)
    }

    @Test func oneAtATimeNewestFirstAndNeverTwice() {
        let videos = [video("older", daysAgo: 12), video("newer", daysAgo: 8)]
        #expect(ProducerRetro.due(in: videos, answered: [], now: TestClock.now)?.id == "newer")
        #expect(ProducerRetro.due(in: videos, answered: ["newer"], now: TestClock.now)?.id == "older")
        #expect(ProducerRetro.due(in: videos, answered: ["newer", "older"], now: TestClock.now) == nil)
    }

    @Test func datesComeFromYouTubeThenTheLastChangeThenFirstSight() {
        let log = freshLog()
        let items = [
            ContentItem(id: "yt", title: "On YouTube", status: .published),
            ContentItem(id: "old", title: "Old", status: .published, updatedAt: TestClock.days(-90)),
            ContentItem(id: "new", title: "New", status: .published),
            ContentItem(id: "draft", title: "Draft", status: .editing),
        ]
        let youtube = [PublishedVideo(
            id: "v1", title: "On YouTube", publishedAt: TestClock.days(-9), contentItemID: "yt", captures: []
        )]
        let videos = ProducerRetro.publishedVideos(items: items, rooms: [], youtube: youtube, log: log, now: TestClock.now)
        let dates = Dictionary(uniqueKeysWithValues: videos.map { ($0.id, $0.publishedOn) })
        #expect(dates.keys.sorted() == ["item:new", "item:old", "item:yt"])
        #expect(dates["item:yt"] == TestClock.days(-9))
        // Published long before install: not asked about.
        #expect(dates["item:old"] == TestClock.days(-90))
        #expect(dates["item:new"] == TestClock.now)

        // The first sighting sticks.
        let later = ProducerRetro.publishedVideos(items: items, rooms: [], youtube: [], log: log, now: TestClock.days(7))
        #expect(later.first { $0.id == "item:new" }?.publishedOn == TestClock.now)
        #expect(ProducerRetro.due(in: later, answered: log.answered, now: TestClock.days(7))?.id == "item:new")
    }

    @Test func roomsWithoutACardCountOnce() {
        let log = freshLog()
        let items = [ContentItem(id: "c1", title: "Card", status: .published)]
        let rooms = [
            makeRoom(id: "linked", stage: .published, contentItemID: "c1"),
            makeRoom(id: "alone", stage: .published, updatedAt: TestClock.days(-8)),
            makeRoom(id: "filming", stage: .filming),
        ]
        let videos = ProducerRetro.publishedVideos(items: items, rooms: rooms, youtube: [], log: log, now: TestClock.now)
        #expect(videos.map(\.id).sorted() == ["item:c1", "room:alone"])
        #expect(videos.first { $0.id == "item:c1" }?.roomID == "linked")
    }

    @Test func movingInTheAppRecordsTheDay() {
        let log = freshLog()
        _ = log.publishedOn("item:x", youtube: nil, firstSeen: TestClock.days(-40))
        log.recordMove(toPublished: "item:x", at: TestClock.now)
        #expect(log.publishedOn("item:x", youtube: nil, firstSeen: TestClock.days(5)) == TestClock.now)
    }

    @Test func answersAreTheCreatorsOwnNotesAndBlanksAreLeftOut() {
        let entries = ProducerRetro.entries(
            for: [.worked: "  The cold open  ", .change: " ", .filming: "Rushed"],
            title: "Studio tour"
        )
        #expect(entries.count == 2)
        #expect(entries.allSatisfy { $0.source == .you && $0.category == .lesson })
        #expect(entries[0].text == "\u{201C}Studio tour\u{201D}, what worked: The cold open")
        #expect(entries[1].text.hasSuffix("filming: Rushed"))
    }

    @Test func savingPutsEachAnswerInMemoryOnce() async throws {
        let api = MockCreatorAPI(latency: .zero, memory: [])
        let model = HomeModel(api: api)
        var saved: [ProducerRetro.Question] = []
        let video = ProducerRetro.Video(id: "item:test-\(UUID().uuidString)", title: "T", publishedOn: TestClock.now)
        try await model.saveRetro(video, answers: [.worked: "A", .filming: "B"]) { saved.append($0) }
        #expect(saved == [.worked, .filming])
        let memory = try await api.listMemory()
        #expect(memory.count == 2)
        #expect(PublishLog.shared.answered.contains(video.id))
    }
}

@Suite("Without a YouTube channel")
@MainActor
struct NoChannelTests {

    @Test func homeLoadsWithEverythingButTheChannel() async {
        let model = HomeModel(api: MockCreatorAPI(latency: .zero, hasChannel: false))
        await model.load()
        #expect(model.phase == .loaded)
        #expect(model.channel == .notConnected)
        #expect(!model.pipeline.isEmpty)
        #expect(!model.rooms.isEmpty)
        #expect(!model.scripts.isEmpty)
    }

    @Test func homeWithAChannelIsConnected() async {
        let model = HomeModel(api: MockCreatorAPI(latency: .zero))
        await model.load()
        #expect(model.channel == .connected)
    }

    @Test func theAnalystSaysHowToConnectInsteadOfFailing() async {
        let model = CoachModel(api: MockCreatorAPI(latency: .zero, hasChannel: false), progress: InsightProgressLog(owner: .device, defaults: UserDefaults(suiteName: UUID().uuidString)!))
        await model.load()
        #expect(model.phase == .loaded)
        #expect(model.channel == .notConnected)
        #expect(model.insights.isEmpty && model.videos.isEmpty)
    }

    @Test func connectionIsReadFromTheDashboard() {
        #expect(ChannelConnection(dashboard: nil) == .unknown)
        #expect(ChannelConnection(dashboard: DashboardSnapshot(channelTitle: nil, history: [])) == .notConnected)
        #expect(ChannelConnection(dashboard: SampleData.dashboard) == .connected)
    }

    @Test func roomsScriptsAndIdeasDontNeedAChannel() async throws {
        let api = MockCreatorAPI(latency: .zero, hasChannel: false)
        #expect(try await !api.listIdeas().isEmpty)
        #expect(try await !api.listScripts().isEmpty)
        #expect(try await !api.listRooms().isEmpty)
        #expect(try await api.listPublishedVideos().isEmpty)
    }
}
