//
//  StageSyncTests.swift
//  CreatorOSTests
//
//  A video's stage lives in two places: its Pipeline card and its Video
//  Room. Moving either one moves the other, and an idea or script always
//  finds the same room. Runs against MockCreatorAPI: no network.
//

import Foundation
import Testing
@testable import CreatorOS

@Suite("Linking ideas, scripts and cards to rooms")
struct RoomLinkTests {

    private let rooms = [
        makeRoom(id: "direct", ideaID: "i9", contentItemID: "c1"),
        makeRoom(id: "byIdea", ideaID: "i2"),
        makeRoom(id: "byScript", scriptID: "s3"),
    ]

    @Test func aCardFindsItsRoomDirectlyFirstThenThroughItsIdea() {
        let direct = ContentItem(id: "c1", title: "", status: .idea, ideaId: "i2")
        let viaIdea = ContentItem(id: "c2", title: "", status: .idea, ideaId: "i2")
        let unlinked = ContentItem(id: "c3", title: "", status: .idea)

        #expect(ProducerStandup.room(for: direct, in: rooms)?.id == "direct")
        #expect(ProducerStandup.room(for: viaIdea, in: rooms)?.id == "byIdea")
        #expect(ProducerStandup.room(for: unlinked, in: rooms) == nil)
    }

    @Test func aScriptFindsItsRoomDirectlyOrThroughItsIdea() async {
        let model = ScriptStudioModel(api: MockCreatorAPI(latency: .zero))
        await model.load()

        // Sample data: s1 → r1 and s2 → r2, both linked by script id.
        for script in model.scripts {
            #expect(model.room(for: script)?.scriptID == script.id, "\(script.id)")
        }

        // A new script for idea i2 has no room of its own yet: it finds
        // r3, the room for its idea.
        let draft = Script(
            id: "new", title: "Studio tour", hook: "", intro: "", body: "", outro: "",
            hookComplete: false, introComplete: false, bodyComplete: false, outroComplete: false,
            ideaId: "i2", updatedAt: TestClock.now
        )
        #expect(model.room(for: draft)?.id == "r3")
    }
}

@Suite("Stage sync")
struct StageSyncTests {

    private func pipelineItem(_ id: ContentItem.ID, in api: MockCreatorAPI) async throws -> ContentItem {
        try #require(try await api.listPipeline().first { $0.id == id })
    }

    private func room(_ id: VideoRoom.ID, in api: MockCreatorAPI) async throws -> VideoRoom {
        try #require(try await api.listRooms().first { $0.id == id })
    }

    @Test func movingARoomMovesItsCard() async throws {
        let api = MockCreatorAPI(latency: .zero)
        let r2 = try await room("r2", in: api)                     // editing, card c3
        #expect(try await pipelineItem("c3", in: api).status == .editing)

        let stored = try await TeamDesk.shared.moveStage(of: r2, to: .published, api: api)

        #expect(stored.stage == .published)
        #expect(try await room("r2", in: api).stage == .published)
        #expect(try await pipelineItem("c3", in: api).status == .published)
    }

    @Test func movingACardMovesItsRoom() async throws {
        let api = MockCreatorAPI(latency: .zero)
        let moved = try await api.moveContentItem(id: "c1", to: .editing)   // r1 is filming

        await TeamDesk.shared.syncRoomStage(for: moved, api: api)

        #expect(try await room("r1", in: api).stage == .editing)
    }

    @Test func theBoardMovesTheRoomToo() async throws {
        let api = MockCreatorAPI(latency: .zero)
        let board = PipelineModel(api: api)
        await board.load()

        await board.move("c2", to: .scripted)                      // r3 is at idea

        #expect(board.item(id: "c2")?.status == .scripted)
        #expect(board.errorMessage == nil)
        #expect(try await room("r3", in: api).stage == .scripted)
        #expect(board.room(for: try #require(board.item(id: "c2")))?.stage == .scripted)
    }

    @Test func aCardWithoutARoomMovesAlone() async throws {
        let api = MockCreatorAPI(latency: .zero)
        let before = try await api.listRooms()

        let moved = try await api.moveContentItem(id: "c4", to: .editing)   // published, no room
        await TeamDesk.shared.syncRoomStage(for: moved, api: api)

        #expect(try await api.listRooms() == before)
    }

    @Test func movingToTheSameStageChangesNothing() async throws {
        let api = MockCreatorAPI(latency: .zero)
        let r1 = try await room("r1", in: api)
        _ = try await TeamDesk.shared.moveStage(of: r1, to: r1.stage, api: api)

        #expect(try await pipelineItem("c1", in: api).status == r1.stage)
    }

    @Test func aFailedMoveOnTheBoardRollsBack() async throws {
        let board = PipelineModel(api: FailingMoveAPI())
        await board.load()
        let before = try #require(board.item(id: "c1")?.status)

        await board.move("c1", to: .published)

        #expect(board.item(id: "c1")?.status == before)
        #expect(board.errorMessage != nil)
    }
}

/// MockCreatorAPI whose card moves always fail, as if offline.
nonisolated private struct FailingMoveAPI: CreatorAPI {
    let base: MockCreatorAPI

    /// The mock's initializer is main-actor isolated (it reads SampleData).
    @MainActor init() {
        base = MockCreatorAPI(latency: .zero)
    }

    func listIdeas() async throws -> [Idea] { try await base.listIdeas() }
    func createIdea(_ idea: NewIdea) async throws -> Idea { try await base.createIdea(idea) }
    func updateIdea(_ idea: Idea) async throws -> Idea { try await base.updateIdea(idea) }
    func deleteIdea(id: Idea.ID) async throws { try await base.deleteIdea(id: id) }
    func listSeries() async throws -> [Series] { try await base.listSeries() }
    func listScripts() async throws -> [Script] { try await base.listScripts() }
    func getScript(id: Script.ID) async throws -> Script { try await base.getScript(id: id) }
    func updateScript(_ script: Script) async throws -> Script { try await base.updateScript(script) }
    func deleteScript(id: Script.ID) async throws { try await base.deleteScript(id: id) }
    func createScript(title: String, ideaID: Idea.ID?) async throws -> Script {
        try await base.createScript(title: title, ideaID: ideaID)
    }
    func listPipeline() async throws -> [ContentItem] { try await base.listPipeline() }
    func createContentItem(title: String, ideaID: Idea.ID?, scriptID: Script.ID?) async throws -> ContentItem {
        try await base.createContentItem(title: title, ideaID: ideaID, scriptID: scriptID)
    }
    func setDueDate(id: ContentItem.ID, to date: Date?) async throws -> ContentItem {
        try await base.setDueDate(id: id, to: date)
    }
    func updateContentItem(id: ContentItem.ID, status: PipelineStatus, dueDate: Date?) async throws -> ContentItem {
        throw CreatorAPIError.offline
    }
    func deleteContentItem(id: ContentItem.ID) async throws { try await base.deleteContentItem(id: id) }
    func linkContentItem(id: ContentItem.ID, ideaID: Idea.ID?, scriptID: Script.ID?) async throws -> ContentItem {
        try await base.linkContentItem(id: id, ideaID: ideaID, scriptID: scriptID)
    }
    func moveContentItem(id: ContentItem.ID, to status: PipelineStatus) async throws -> ContentItem {
        throw CreatorAPIError.offline
    }
    func dashboardSnapshot() async throws -> DashboardSnapshot { try await base.dashboardSnapshot() }
    func coachInsights() async throws -> [CoachInsight] { try await base.coachInsights() }
    func healthScore() async throws -> HealthScore { try await base.healthScore() }
    func listPublishedVideos() async throws -> [PublishedVideo] { try await base.listPublishedVideos() }
    func listRooms() async throws -> [VideoRoom] { try await base.listRooms() }
    func getRoom(id: VideoRoom.ID) async throws -> VideoRoom { try await base.getRoom(id: id) }
    func createRoom(_ room: NewVideoRoom) async throws -> VideoRoom { try await base.createRoom(room) }
    func updateRoom(_ room: VideoRoom) async throws -> VideoRoom { try await base.updateRoom(room) }
    func deleteRoom(id: VideoRoom.ID) async throws { try await base.deleteRoom(id: id) }
    func listContributions(roomID: VideoRoom.ID) async throws -> [Contribution] { try await base.listContributions(roomID: roomID) }
    func createContribution(_ contribution: NewContribution) async throws -> Contribution { try await base.createContribution(contribution) }
    func updateContribution(_ contribution: Contribution) async throws -> Contribution { try await base.updateContribution(contribution) }
    func deleteContribution(id: Contribution.ID) async throws { try await base.deleteContribution(id: id) }
    func listHandoffs(roomID: VideoRoom.ID) async throws -> [Handoff] { try await base.listHandoffs(roomID: roomID) }
    func createHandoff(_ handoff: NewHandoff) async throws -> Handoff { try await base.createHandoff(handoff) }
    func listMemory() async throws -> [ChannelMemoryEntry] { try await base.listMemory() }
    func createMemoryEntry(_ entry: NewMemoryEntry) async throws -> ChannelMemoryEntry { try await base.createMemoryEntry(entry) }
    func updateMemoryEntry(_ entry: ChannelMemoryEntry) async throws -> ChannelMemoryEntry { try await base.updateMemoryEntry(entry) }
    func deleteMemoryEntry(id: ChannelMemoryEntry.ID) async throws { try await base.deleteMemoryEntry(id: id) }
}
