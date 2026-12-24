//
//  LocalStoreTests.swift
//  CreatorOSTests
//
//  The local store and its sync queue: data survives a relaunch, edits made
//  offline wait and then reach the server, last write wins on `updatedAt`,
//  ids the server assigns replace local ones, and wiping leaves nothing.
//  The "server" is MockCreatorAPI behind a switch that can go offline.
//

import Foundation
import Testing
@testable import CreatorOS

@MainActor
@Suite struct LocalStoreTests {

    let server = SwitchableRemote()
    let store = LocalStore(owner: .account, location: .inMemory)

    var api: CachedCreatorAPI {
        CachedCreatorAPI(store: store, remote: server, passthrough: server)
    }

    // MARK: Device store

    @Test func deviceStoreSurvivesARelaunch() async throws {
        let url = URL.temporaryDirectory.appending(path: "LocalStoreTests-\(UUID().uuidString).store")
        defer { try? FileManager.default.removeItem(at: url) }

        do {
            let first = LocalStore(owner: .device, location: .file(url))
            let api = CachedCreatorAPI(store: first, remote: nil, passthrough: MockCreatorAPI(latency: .zero))
            _ = try await api.createIdea(NewIdea(title: "Made offline, kept forever"))
        }

        let reopened = LocalStore(owner: .device, location: .file(url))
        let titles = reopened.values(.idea, as: Idea.self).map(\.title)
        #expect(titles == ["Made offline, kept forever"])
    }

    @Test func deviceStoreNeverShowsWaitingToSync() async throws {
        let device = LocalStore(owner: .device, location: .inMemory)
        let api = CachedCreatorAPI(store: device, remote: nil, passthrough: MockCreatorAPI(latency: .zero))
        let idea = try await api.createIdea(NewIdea(title: "Nothing to sync to"))
        #expect(!device.isPending(.idea, id: idea.id))
    }

    // MARK: Offline edits

    @Test func offlineEditIsReadableAndSyncsLater() async throws {
        let api = api
        _ = try await api.listIdeas()
        await server.setOnline(false)

        var idea = try #require(try await api.listIdeas().first { $0.id == "i2" })
        idea.title = "Studio tour, edited on the train"
        _ = try await api.updateIdea(idea)

        #expect(store.isPending(.idea, id: "i2"))
        #expect(try await api.listIdeas().first { $0.id == "i2" }?.title == "Studio tour, edited on the train")

        await server.setOnline(true)
        await api.sync()

        #expect(!store.isPending(.idea, id: "i2"))
        #expect(try await server.base.listIdeas().first { $0.id == "i2" }?.title == "Studio tour, edited on the train")
    }

    @Test func offlineCreateTakesTheServerIDAndLinksFollow() async throws {
        let api = api
        _ = try await api.listIdeas()
        _ = try await api.listRooms()
        await server.setOnline(false)

        let idea = try await api.createIdea(NewIdea(title: "Shot on a phone"))
        let room = try await api.createRoom(NewVideoRoom(title: "Shot on a phone", stage: .idea, ideaID: idea.id))
        #expect(idea.id.hasPrefix("local-"))
        #expect(room.ideaID == idea.id)

        await server.setOnline(true)
        await api.sync()

        let serverIdea = try #require(try await server.base.listIdeas().first { $0.title == "Shot on a phone" })
        let serverRoom = try #require(try await server.base.listRooms().first { $0.title == "Shot on a phone" })
        #expect(store.resolve(idea.id) == serverIdea.id)
        #expect(store.resolve(room.id) == serverRoom.id)
        #expect(serverRoom.ideaID == serverIdea.id)
        #expect(store.value(.room, id: serverRoom.id, as: VideoRoom.self)?.ideaID == serverIdea.id)
        #expect(store.pendingRecords().isEmpty)
    }

    @Test func offlineContributionInANewRoomSyncsInOnePass() async throws {
        let api = api
        _ = try await api.listRooms()
        await server.setOnline(false)

        let room = try await api.createRoom(NewVideoRoom(title: "Desk setup", stage: .idea))
        let note = try await api.createContribution(NewContribution(
            roomID: room.id, author: .writer, kind: .recommendation, confidence: .exploratory,
            evidence: [], body: "Open on the finished desk.", target: .brief
        ))
        var accepted = note
        accepted.status = .accepted
        _ = try await api.updateContribution(accepted)

        await server.setOnline(true)
        await api.sync()

        let serverRoom = try #require(try await server.base.listRooms().first { $0.title == "Desk setup" })
        let contributions = try await server.base.listContributions(roomID: serverRoom.id)
        #expect(contributions.map(\.status) == [.accepted])
        #expect(store.pendingRecords().isEmpty)
    }

    @Test func offlinePipelineMoveSyncs() async throws {
        let api = api
        _ = try await api.listPipeline()
        await server.setOnline(false)

        _ = try await api.moveContentItem(id: "c2", to: .filming)
        #expect(store.isPending(.contentItem, id: "c2"))

        await server.setOnline(true)
        await api.sync()

        #expect(try await server.base.listPipeline().first { $0.id == "c2" }?.status == .filming)
        #expect(!store.isPending(.contentItem, id: "c2"))
    }

    // MARK: Deletes

    @Test func offlineDeleteIsHiddenThenSent() async throws {
        let api = api
        _ = try await api.listIdeas()
        await server.setOnline(false)

        try await api.deleteIdea(id: "i2")
        #expect(try await api.listIdeas().contains { $0.id == "i2" } == false)
        #expect(store.isPending(.idea, id: "i2"))

        await server.setOnline(true)
        await api.sync()

        #expect(try await server.base.listIdeas().contains { $0.id == "i2" } == false)
        #expect(store.record(.idea, id: "i2") == nil)
    }

    @Test func createThenDeleteSendsNothing() async throws {
        let api = api
        _ = try await api.listIdeas()
        await server.setOnline(false)

        let idea = try await api.createIdea(NewIdea(title: "Never mind"))
        try await api.deleteIdea(id: idea.id)
        #expect(store.pendingRecords().isEmpty)

        await server.setOnline(true)
        await api.sync()
        #expect(try await server.base.listIdeas().contains { $0.title == "Never mind" } == false)
    }

    @Test func serverDeletionRemovesTheCopyButKeepsUnsentWork() async throws {
        let api = api
        _ = try await api.listIdeas()
        let mine = Idea(id: "local-1", title: "Not sent yet", notes: nil, createdAt: .now, updatedAt: .now)
        store.saveLocal(mine, kind: .idea, id: mine.id, isNew: true)

        let remaining = SampleData.ideas.filter { $0.id != "i2" }
        store.merge(remaining, kind: .idea, id: \.id, updatedAt: \.updatedAt)

        #expect(store.record(.idea, id: "i2") == nil)
        #expect(store.record(.idea, id: "local-1") != nil)
        #expect(store.isPending(.idea, id: "local-1"))
    }

    // MARK: Last write wins

    @Test func newerServerEditWins() async throws {
        let api = api
        _ = try await api.listIdeas()
        await server.setOnline(false)

        var local = try #require(store.value(.idea, id: "i2", as: Idea.self))
        local.title = "Older local title"
        _ = try await api.updateIdea(local)

        // Someone edits the same idea on the web afterwards.
        var remote = local
        remote.title = "Newer web title"
        _ = try await server.base.updateIdea(remote)

        await server.setOnline(true)
        await api.sync()

        #expect(store.value(.idea, id: "i2", as: Idea.self)?.title == "Newer web title")
        #expect(try await server.base.listIdeas().first { $0.id == "i2" }?.title == "Newer web title")
        #expect(!store.isPending(.idea, id: "i2"))
    }

    @Test func newerLocalEditWins() async throws {
        let api = api
        _ = try await api.listIdeas()
        await server.setOnline(false)

        var remote = try #require(store.value(.idea, id: "i2", as: Idea.self))
        remote.title = "Older web title"
        _ = try await server.base.updateIdea(remote)

        var local = remote
        local.title = "Newer local title"
        _ = try await api.updateIdea(local)

        await server.setOnline(true)
        await api.sync()

        #expect(store.value(.idea, id: "i2", as: Idea.self)?.title == "Newer local title")
        #expect(try await server.base.listIdeas().first { $0.id == "i2" }?.title == "Newer local title")
    }

    // MARK: First read, wipe

    @Test func firstReadOfflineWithNothingStoredSaysOffline() async {
        await server.setOnline(false)
        await #expect(throws: CreatorAPIError.offline) {
            _ = try await api.listIdeas()
        }
    }

    @Test func wipeLeavesNothing() async throws {
        let api = api
        _ = try await api.listIdeas()
        await server.setOnline(false)
        _ = try await api.createIdea(NewIdea(title: "Queued"))

        store.wipe()

        #expect(store.isEmpty)
        #expect(store.pendingRecords().isEmpty)
        #expect(store.pendingKeys.isEmpty)
        #expect(!store.hasPulled(.idea))
    }

    // MARK: Upload after sign-in

    @Test func uploadMovesOnlyWhatTheCreatorMade() async throws {
        let device = LocalStore(owner: .device, location: .inMemory)
        DeviceData.seed(device)
        let deviceAPI = CachedCreatorAPI(store: device, remote: nil, passthrough: MockCreatorAPI(latency: .zero))
        #expect(DeviceData.summary(of: device) == nil)

        // In sample series se1, which the account doesn't have.
        _ = try await deviceAPI.createIdea(NewIdea(title: "Made signed out", seriesId: "se1", episodeNumber: 2))
        _ = try await deviceAPI.createMemoryEntry(NewMemoryEntry(category: .audience, text: "Mostly beginners", source: .you))
        #expect(DeviceData.summary(of: device) == DeviceData.Summary(ideas: 1, rooms: 0, notes: 1))

        DeviceData.upload(from: device, to: store)

        let uploaded = try #require(store.values(.idea, as: Idea.self).first)
        #expect(store.values(.idea, as: Idea.self).count == 1)
        #expect(uploaded.title == "Made signed out")
        #expect(uploaded.seriesId == nil)
        #expect(uploaded.episodeNumber == nil)
        #expect(store.isPending(.idea, id: uploaded.id))
        #expect(store.values(.memory, as: ChannelMemoryEntry.self).count == 1)

        // Samples stay on the device; the creator's records left it.
        #expect(DeviceData.summary(of: device) == nil)
        #expect(device.value(.idea, id: "i1", as: Idea.self) != nil)
    }
}

// MARK: - A server that can go offline

/// MockCreatorAPI with a network switch. Offline, every call throws
/// `.offline`, like LiveCreatorAPI with no signal.
nonisolated struct SwitchableRemote: CreatorAPI {
    let base: MockCreatorAPI

    /// The mock's initializer is main-actor isolated (it reads SampleData).
    @MainActor init() {
        base = MockCreatorAPI(latency: .zero)
    }
    private let network = NetworkSwitch()
    /// Every create and link request that reached the server, in order.
    let log = RequestLog()

    func setOnline(_ online: Bool) async { network.set(online) }

    private func check() throws {
        guard network.isOnline else { throw CreatorAPIError.offline }
    }

    func listIdeas() async throws -> [Idea] { try check(); return try await base.listIdeas() }
    func createIdea(_ idea: NewIdea) async throws -> Idea { try check(); log.add("createIdea"); return try await base.createIdea(idea) }
    func updateIdea(_ idea: Idea) async throws -> Idea { try check(); return try await base.updateIdea(idea) }
    func deleteIdea(id: Idea.ID) async throws { try check(); try await base.deleteIdea(id: id) }
    func listSeries() async throws -> [Series] { try check(); return try await base.listSeries() }
    func listScripts() async throws -> [Script] { try check(); return try await base.listScripts() }
    func getScript(id: Script.ID) async throws -> Script { try check(); return try await base.getScript(id: id) }
    func updateScript(_ script: Script) async throws -> Script { try check(); return try await base.updateScript(script) }
    func deleteScript(id: Script.ID) async throws { try check(); log.add("deleteScript"); try await base.deleteScript(id: id) }
    func createScript(title: String, ideaID: Idea.ID?) async throws -> Script {
        try check(); log.add("createScript"); return try await base.createScript(title: title, ideaID: ideaID)
    }
    func listPipeline() async throws -> [ContentItem] { try check(); return try await base.listPipeline() }
    func createContentItem(title: String, ideaID: Idea.ID?, scriptID: Script.ID?) async throws -> ContentItem {
        try check(); log.add("createContentItem")
        return try await base.createContentItem(title: title, ideaID: ideaID, scriptID: scriptID)
    }
    func moveContentItem(id: ContentItem.ID, to status: PipelineStatus) async throws -> ContentItem {
        try check(); return try await base.moveContentItem(id: id, to: status)
    }
    func setDueDate(id: ContentItem.ID, to date: Date?) async throws -> ContentItem {
        try check(); log.add("setDueDate"); return try await base.setDueDate(id: id, to: date)
    }
    func updateContentItem(id: ContentItem.ID, status: PipelineStatus, dueDate: Date?) async throws -> ContentItem {
        try check(); log.add("updateContentItem"); return try await base.updateContentItem(id: id, status: status, dueDate: dueDate)
    }
    func deleteContentItem(id: ContentItem.ID) async throws {
        try check(); log.add("deleteContentItem"); try await base.deleteContentItem(id: id)
    }
    func linkContentItem(id: ContentItem.ID, ideaID: Idea.ID?, scriptID: Script.ID?) async throws -> ContentItem {
        try check(); log.add("linkContentItem")
        return try await base.linkContentItem(id: id, ideaID: ideaID, scriptID: scriptID)
    }
    func dashboardSnapshot() async throws -> DashboardSnapshot { try check(); return try await base.dashboardSnapshot() }
    func coachInsights() async throws -> [CoachInsight] { try check(); return try await base.coachInsights() }
    func healthScore() async throws -> HealthScore { try check(); return try await base.healthScore() }
    func listPublishedVideos() async throws -> [PublishedVideo] { try check(); return try await base.listPublishedVideos() }
    func listRooms() async throws -> [VideoRoom] { try check(); return try await base.listRooms() }
    func getRoom(id: VideoRoom.ID) async throws -> VideoRoom { try check(); return try await base.getRoom(id: id) }
    func createRoom(_ room: NewVideoRoom) async throws -> VideoRoom { try check(); log.add("createRoom"); return try await base.createRoom(room) }
    func updateRoom(_ room: VideoRoom) async throws -> VideoRoom { try check(); return try await base.updateRoom(room) }
    func deleteRoom(id: VideoRoom.ID) async throws { try check(); try await base.deleteRoom(id: id) }
    func listContributions(roomID: VideoRoom.ID) async throws -> [Contribution] {
        try check(); return try await base.listContributions(roomID: roomID)
    }
    func createContribution(_ contribution: NewContribution) async throws -> Contribution {
        try check(); return try await base.createContribution(contribution)
    }
    func updateContribution(_ contribution: Contribution) async throws -> Contribution {
        try check(); return try await base.updateContribution(contribution)
    }
    func deleteContribution(id: Contribution.ID) async throws { try check(); try await base.deleteContribution(id: id) }
    func listHandoffs(roomID: VideoRoom.ID) async throws -> [Handoff] { try check(); return try await base.listHandoffs(roomID: roomID) }
    func createHandoff(_ handoff: NewHandoff) async throws -> Handoff { try check(); return try await base.createHandoff(handoff) }
    func listMemory() async throws -> [ChannelMemoryEntry] { try check(); return try await base.listMemory() }
    func createMemoryEntry(_ entry: NewMemoryEntry) async throws -> ChannelMemoryEntry {
        try check(); return try await base.createMemoryEntry(entry)
    }
    func updateMemoryEntry(_ entry: ChannelMemoryEntry) async throws -> ChannelMemoryEntry {
        try check(); return try await base.updateMemoryEntry(entry)
    }
    func deleteMemoryEntry(id: ChannelMemoryEntry.ID) async throws { try check(); try await base.deleteMemoryEntry(id: id) }
}

/// What reached the server, shared by copies of the struct.
nonisolated final class RequestLog: @unchecked Sendable {
    private let lock = NSLock()
    private var entries: [String] = []

    var all: [String] { lock.withLock { entries } }
    func add(_ entry: String) { lock.withLock { entries.append(entry) } }
}

/// The switch itself, shared by copies of the struct.
nonisolated final class NetworkSwitch: @unchecked Sendable {
    private let lock = NSLock()
    private var online = true

    var isOnline: Bool { lock.withLock { online } }
    func set(_ value: Bool) { lock.withLock { online = value } }
}
