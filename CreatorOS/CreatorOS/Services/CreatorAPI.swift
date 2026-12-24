//
//  CreatorAPI.swift
//  CreatorOS
//
//  The one seam between native screens and CreatorOS data. Screens read the
//  client from the environment (`@Environment(\.creatorAPI)`) and never know
//  which implementation they're talking to.
//
//  AuthSession picks the implementation: `LiveCreatorAPI` (/api/v1, bearer
//  token) when a token is in the Keychain, otherwise `MockCreatorAPI`
//  (in-memory SampleData).
//

import SwiftUI

// MARK: - Protocol

protocol CreatorAPI: Sendable {

    // Idea Lab
    func listIdeas() async throws -> [Idea]
    func createIdea(_ idea: NewIdea) async throws -> Idea
    /// Saves title, notes and series fields. Returns the stored idea.
    func updateIdea(_ idea: Idea) async throws -> Idea
    func deleteIdea(id: Idea.ID) async throws
    /// The series an idea can belong to (for the series picker).
    func listSeries() async throws -> [Series]

    // Script Studio
    func listScripts() async throws -> [Script]
    func getScript(id: Script.ID) async throws -> Script
    /// A new, empty script, linked to the idea it's for (POST /scripts).
    func createScript(title: String, ideaID: Idea.ID?) async throws -> Script
    /// Saves every section and its completion state. Returns the stored script.
    func updateScript(_ script: Script) async throws -> Script
    /// Deletes a script (DELETE /scripts/{id}, 204). Its room and card
    /// stay; they just lose the link to it.
    func deleteScript(id: Script.ID) async throws

    // Pipeline
    func listPipeline() async throws -> [ContentItem]
    /// A new card in the Idea stage (POST /pipeline).
    func createContentItem(title: String, ideaID: Idea.ID?, scriptID: Script.ID?) async throws -> ContentItem
    func moveContentItem(id: ContentItem.ID, to status: PipelineStatus) async throws -> ContentItem
    /// Sets both links at once; nil unlinks (PATCH /pipeline/{id} `link`).
    func linkContentItem(id: ContentItem.ID, ideaID: Idea.ID?, scriptID: Script.ID?) async throws -> ContentItem
    /// Sets the due date, or clears it with nil (PATCH /pipeline/{id}
    /// `dueDate`). Callers pass noon on the chosen day (DueDate.storedDate).
    func setDueDate(id: ContentItem.ID, to date: Date?) async throws -> ContentItem
    /// Status and due date in one request (the offline queue's update for
    /// a card). A nil date clears it.
    func updateContentItem(id: ContentItem.ID, status: PipelineStatus, dueDate: Date?) async throws -> ContentItem
    /// Takes a card off the Pipeline (DELETE /pipeline/{id}, 204). Its
    /// idea, script and room stay; the room just loses the link to it.
    func deleteContentItem(id: ContentItem.ID) async throws

    // Home and Coach
    func dashboardSnapshot() async throws -> DashboardSnapshot
    func coachInsights() async throws -> [CoachInsight]
    func healthScore() async throws -> HealthScore

    // The Analyst
    /// Published videos with YouTube's captured counts, newest first.
    func listPublishedVideos() async throws -> [PublishedVideo]

    // The team: Video Rooms
    /// Most recently updated first.
    func listRooms() async throws -> [VideoRoom]
    func getRoom(id: VideoRoom.ID) async throws -> VideoRoom
    func createRoom(_ room: NewVideoRoom) async throws -> VideoRoom
    func updateRoom(_ room: VideoRoom) async throws -> VideoRoom
    /// Also deletes the room's contributions.
    func deleteRoom(id: VideoRoom.ID) async throws

    // The team: contributions
    /// One room's contributions, oldest first (the order they were made).
    func listContributions(roomID: VideoRoom.ID) async throws -> [Contribution]
    func createContribution(_ contribution: NewContribution) async throws -> Contribution
    /// Saves status and body (accept, edit, dismiss). Labels never change.
    func updateContribution(_ contribution: Contribution) async throws -> Contribution
    func deleteContribution(id: Contribution.ID) async throws

    // The team: handoffs (the room's activity)
    /// One room's handoffs, oldest first.
    func listHandoffs(roomID: VideoRoom.ID) async throws -> [Handoff]
    func createHandoff(_ handoff: NewHandoff) async throws -> Handoff

    // The team: Channel Memory
    func listMemory() async throws -> [ChannelMemoryEntry]
    func createMemoryEntry(_ entry: NewMemoryEntry) async throws -> ChannelMemoryEntry
    func updateMemoryEntry(_ entry: ChannelMemoryEntry) async throws -> ChannelMemoryEntry
    func deleteMemoryEntry(id: ChannelMemoryEntry.ID) async throws
}

nonisolated enum CreatorAPIError: LocalizedError, Equatable {
    case notFound
    case invalid(String)
    /// No token, or the server rejected it (401). AuthSession signs out.
    case signedOut
    case offline
    case server(status: Int)
    /// The server answered with something the app couldn't read.
    case unexpectedResponse

    var errorDescription: String? {
        switch self {
        case .notFound: "That item no longer exists. It may have been deleted on another device."
        case .invalid(let reason): reason
        case .signedOut: "You've been signed out of CreatorOS. Sign in again to see your account."
        case .offline: "You're offline. Check your connection and try again."
        case .server: "CreatorOS is having trouble right now. Try again in a moment."
        case .unexpectedResponse: "Something went wrong talking to CreatorOS. Try again."
        }
    }
}

// MARK: - Environment

extension EnvironmentValues {
    /// The data client for native screens. CreatorOSApp sets it once at the
    /// root; previews get the shared mock by default.
    @Entry var creatorAPI: any CreatorAPI = MockCreatorAPI.shared
}

// MARK: - Mock

/// In-memory stand-in for the backend, seeded from SampleData. Each call
/// waits a short, realistic moment so loading states get exercised. Changes
/// last until the app quits.
actor MockCreatorAPI: CreatorAPI {

    /// One shared instance, so the environment's default value is stable
    /// (a new mock per read would throw away every change).
    static let shared = MockCreatorAPI()

    private let latency: Duration
    private var ideas: [Idea]
    private var scripts: [Script]
    private var pipeline: [ContentItem]
    private var rooms: [VideoRoom]
    private var contributions: [Contribution]
    private var handoffs: [Handoff]
    private var memory: [ChannelMemoryEntry]
    /// False answers like the server for an account with no YouTube channel:
    /// no dashboard title or history, no insights or published videos, and
    /// an "Insufficient Data" health score.
    private let hasChannel: Bool
    /// The channel's captures; the sample week unless a preview passes its own.
    private let dashboard: DashboardSnapshot

    /// Pass `.zero` latency for previews and tests, `ideas: []` or
    /// `memory: []` to see empty states, and `hasChannel: false` for an
    /// account without YouTube connected. `dashboard` replaces the sample
    /// captures (a month with gaps, a single capture).
    init(
        latency: Duration = .milliseconds(350),
        ideas: [Idea] = SampleData.ideas,
        memory: [ChannelMemoryEntry] = SampleData.channelMemory,
        hasChannel: Bool = true,
        scripts: [Script] = SampleData.scripts,
        pipeline: [ContentItem] = SampleData.pipeline,
        rooms: [VideoRoom] = SampleData.rooms,
        dashboard: DashboardSnapshot = SampleData.dashboard
    ) {
        self.dashboard = dashboard
        self.latency = latency
        self.hasChannel = hasChannel
        self.ideas = ideas
        self.scripts = scripts
        self.pipeline = pipeline
        self.rooms = rooms
        contributions = SampleData.contributions
        handoffs = SampleData.handoffs
        self.memory = memory
    }

    // MARK: Idea Lab

    func listIdeas() async throws -> [Idea] {
        try await simulateNetwork()
        return ideas.sorted { $0.updatedAt > $1.updatedAt }
    }

    func createIdea(_ newIdea: NewIdea) async throws -> Idea {
        try await simulateNetwork()
        let title = try Self.validatedTitle(newIdea.title)
        let now = Date.now
        let idea = Idea(
            id: UUID().uuidString,
            title: title,
            notes: newIdea.notes,
            seriesId: newIdea.seriesId,
            episodeNumber: newIdea.episodeNumber,
            createdAt: now,
            updatedAt: now
        )
        ideas.append(idea)
        return idea
    }

    func updateIdea(_ idea: Idea) async throws -> Idea {
        try await simulateNetwork()
        guard let index = ideas.firstIndex(where: { $0.id == idea.id }) else {
            throw CreatorAPIError.notFound
        }
        var stored = idea
        stored.title = try Self.validatedTitle(idea.title)
        stored.updatedAt = .now
        ideas[index] = stored
        return stored
    }

    func deleteIdea(id: Idea.ID) async throws {
        try await simulateNetwork()
        guard let index = ideas.firstIndex(where: { $0.id == id }) else {
            throw CreatorAPIError.notFound
        }
        ideas.remove(at: index)
    }

    func listSeries() async throws -> [Series] {
        try await simulateNetwork()
        return SampleData.series
    }

    // MARK: Script Studio

    func listScripts() async throws -> [Script] {
        try await simulateNetwork()
        return scripts.sorted { $0.updatedAt > $1.updatedAt }
    }

    func getScript(id: Script.ID) async throws -> Script {
        try await simulateNetwork()
        guard let script = scripts.first(where: { $0.id == id }) else {
            throw CreatorAPIError.notFound
        }
        return script
    }

    func createScript(title: String, ideaID: Idea.ID?) async throws -> Script {
        try await simulateNetwork()
        try requireLinks(ideaID: ideaID, scriptID: nil)
        let script = Script.empty(id: UUID().uuidString, title: try Self.validatedTitle(title), ideaId: ideaID)
        scripts.append(script)
        return script
    }

    func updateScript(_ script: Script) async throws -> Script {
        try await simulateNetwork()
        guard let index = scripts.firstIndex(where: { $0.id == script.id }) else {
            throw CreatorAPIError.notFound
        }
        var stored = script
        stored.title = try Self.validatedTitle(script.title)
        stored.updatedAt = .now
        scripts[index] = stored
        return stored
    }

    func deleteScript(id: Script.ID) async throws {
        try await simulateNetwork()
        guard let index = scripts.firstIndex(where: { $0.id == id }) else {
            throw CreatorAPIError.notFound
        }
        scripts.remove(at: index)
        // The room and card stay, without the link.
        for card in pipeline.indices where pipeline[card].scriptId == id {
            pipeline[card].scriptId = nil
        }
        for room in rooms.indices where rooms[room].scriptID == id {
            rooms[room].scriptID = nil
        }
    }

    // MARK: Pipeline

    func listPipeline() async throws -> [ContentItem] {
        try await simulateNetwork()
        return pipeline
    }

    func createContentItem(title: String, ideaID: Idea.ID?, scriptID: Script.ID?) async throws -> ContentItem {
        try await simulateNetwork()
        try requireLinks(ideaID: ideaID, scriptID: scriptID)
        let item = ContentItem(
            id: UUID().uuidString, title: try Self.validatedTitle(title), status: .idea,
            ideaId: ideaID, scriptId: scriptID, updatedAt: .now
        )
        pipeline.append(item)
        return item
    }

    func moveContentItem(id: ContentItem.ID, to status: PipelineStatus) async throws -> ContentItem {
        try await simulateNetwork()
        guard let index = pipeline.firstIndex(where: { $0.id == id }) else {
            throw CreatorAPIError.notFound
        }
        pipeline[index].status = status
        return pipeline[index]
    }

    func setDueDate(id: ContentItem.ID, to date: Date?) async throws -> ContentItem {
        try await simulateNetwork()
        guard let index = pipeline.firstIndex(where: { $0.id == id }) else {
            throw CreatorAPIError.notFound
        }
        pipeline[index].dueDate = date
        pipeline[index].updatedAt = .now
        return pipeline[index]
    }

    func updateContentItem(id: ContentItem.ID, status: PipelineStatus, dueDate: Date?) async throws -> ContentItem {
        try await simulateNetwork()
        guard let index = pipeline.firstIndex(where: { $0.id == id }) else {
            throw CreatorAPIError.notFound
        }
        pipeline[index].status = status
        pipeline[index].dueDate = dueDate
        pipeline[index].updatedAt = .now
        return pipeline[index]
    }

    func deleteContentItem(id: ContentItem.ID) async throws {
        try await simulateNetwork()
        guard let index = pipeline.firstIndex(where: { $0.id == id }) else {
            throw CreatorAPIError.notFound
        }
        pipeline.remove(at: index)
        // The idea, script and room stay; the room loses the link.
        for room in rooms.indices where rooms[room].contentItemID == id {
            rooms[room].contentItemID = nil
        }
    }

    func linkContentItem(id: ContentItem.ID, ideaID: Idea.ID?, scriptID: Script.ID?) async throws -> ContentItem {
        try await simulateNetwork()
        guard let index = pipeline.firstIndex(where: { $0.id == id }) else {
            throw CreatorAPIError.notFound
        }
        try requireLinks(ideaID: ideaID, scriptID: scriptID)
        pipeline[index].ideaId = ideaID
        pipeline[index].scriptId = scriptID
        pipeline[index].updatedAt = .now
        return pipeline[index]
    }

    // MARK: Home and Coach

    func dashboardSnapshot() async throws -> DashboardSnapshot {
        try await simulateNetwork()
        return hasChannel ? dashboard : DashboardSnapshot(channelTitle: nil, history: [])
    }

    func coachInsights() async throws -> [CoachInsight] {
        try await simulateNetwork()
        return hasChannel ? SampleData.insights : []
    }

    func listPublishedVideos() async throws -> [PublishedVideo] {
        try await simulateNetwork()
        guard hasChannel else { return [] }
        return SampleData.publishedVideos.sorted { $0.publishedAt > $1.publishedAt }
    }

    func healthScore() async throws -> HealthScore {
        try await simulateNetwork()
        return hasChannel ? SampleData.healthScore : SampleData.insufficientHealthScore
    }

    // MARK: The team: Video Rooms

    func listRooms() async throws -> [VideoRoom] {
        try await simulateNetwork()
        return rooms.sorted { $0.updatedAt > $1.updatedAt }
    }

    func getRoom(id: VideoRoom.ID) async throws -> VideoRoom {
        try await simulateNetwork()
        guard let room = rooms.first(where: { $0.id == id }) else {
            throw CreatorAPIError.notFound
        }
        return room
    }

    func createRoom(_ newRoom: NewVideoRoom) async throws -> VideoRoom {
        try await simulateNetwork()
        let now = Date.now
        let room = VideoRoom(
            id: UUID().uuidString,
            title: try Self.validatedTitle(newRoom.title),
            stage: newRoom.stage,
            ideaID: newRoom.ideaID,
            scriptID: newRoom.scriptID,
            contentItemID: newRoom.contentItemID,
            brief: newRoom.brief,
            titleOptions: [],
            shotList: [],
            createdAt: now,
            updatedAt: now,
            researchNotes: newRoom.researchNotes
        )
        rooms.append(room)
        return room
    }

    func updateRoom(_ room: VideoRoom) async throws -> VideoRoom {
        try await simulateNetwork()
        guard let index = rooms.firstIndex(where: { $0.id == room.id }) else {
            throw CreatorAPIError.notFound
        }
        var stored = room
        stored.title = try Self.validatedTitle(room.title)
        stored.updatedAt = .now
        rooms[index] = stored
        return stored
    }

    func deleteRoom(id: VideoRoom.ID) async throws {
        try await simulateNetwork()
        guard let index = rooms.firstIndex(where: { $0.id == id }) else {
            throw CreatorAPIError.notFound
        }
        rooms.remove(at: index)
        contributions.removeAll { $0.roomID == id }
        handoffs.removeAll { $0.roomID == id }
    }

    // MARK: The team: handoffs

    func listHandoffs(roomID: VideoRoom.ID) async throws -> [Handoff] {
        try await simulateNetwork()
        guard rooms.contains(where: { $0.id == roomID }) else {
            throw CreatorAPIError.notFound
        }
        return handoffs.filter { $0.roomID == roomID }.sorted { $0.createdAt < $1.createdAt }
    }

    func createHandoff(_ new: NewHandoff) async throws -> Handoff {
        try await simulateNetwork()
        guard rooms.contains(where: { $0.id == new.roomID }) else {
            throw CreatorAPIError.notFound
        }
        let handoff = Handoff(
            id: UUID().uuidString, roomID: new.roomID,
            from: new.from, to: new.to, target: new.target, createdAt: .now
        )
        handoffs.append(handoff)
        return handoff
    }

    // MARK: The team: contributions

    func listContributions(roomID: VideoRoom.ID) async throws -> [Contribution] {
        try await simulateNetwork()
        guard rooms.contains(where: { $0.id == roomID }) else {
            throw CreatorAPIError.notFound
        }
        return contributions
            .filter { $0.roomID == roomID }
            .sorted { $0.createdAt < $1.createdAt }
    }

    func createContribution(_ new: NewContribution) async throws -> Contribution {
        try await simulateNetwork()
        guard rooms.contains(where: { $0.id == new.roomID }) else {
            throw CreatorAPIError.notFound
        }
        // Contribution's initializer applies the evidence rule to the labels.
        let contribution = Contribution(
            id: UUID().uuidString,
            roomID: new.roomID,
            author: new.author,
            kind: new.kind,
            confidence: new.confidence,
            evidence: new.evidence,
            body: try Self.validatedText(new.body),
            target: new.target,
            createdAt: .now
        )
        contributions.append(contribution)
        return contribution
    }

    func updateContribution(_ contribution: Contribution) async throws -> Contribution {
        try await simulateNetwork()
        guard let index = contributions.firstIndex(where: { $0.id == contribution.id }) else {
            throw CreatorAPIError.notFound
        }
        // Only the creator's decision and wording change; who said it, the
        // labels and the evidence stay as they were proposed.
        var stored = contributions[index]
        stored.body = try Self.validatedText(contribution.body)
        stored.status = contribution.status
        contributions[index] = stored
        return stored
    }

    func deleteContribution(id: Contribution.ID) async throws {
        try await simulateNetwork()
        guard let index = contributions.firstIndex(where: { $0.id == id }) else {
            throw CreatorAPIError.notFound
        }
        contributions.remove(at: index)
    }

    // MARK: The team: Channel Memory

    func listMemory() async throws -> [ChannelMemoryEntry] {
        try await simulateNetwork()
        return memory.sorted { $0.createdAt < $1.createdAt }
    }

    func createMemoryEntry(_ new: NewMemoryEntry) async throws -> ChannelMemoryEntry {
        try await simulateNetwork()
        let entry = ChannelMemoryEntry(
            id: UUID().uuidString,
            category: new.category,
            text: try Self.validatedText(new.text),
            source: new.source,
            createdAt: .now
        )
        memory.append(entry)
        return entry
    }

    func updateMemoryEntry(_ entry: ChannelMemoryEntry) async throws -> ChannelMemoryEntry {
        try await simulateNetwork()
        guard let index = memory.firstIndex(where: { $0.id == entry.id }) else {
            throw CreatorAPIError.notFound
        }
        var stored = entry
        stored.text = try Self.validatedText(entry.text)
        memory[index] = stored
        return stored
    }

    func deleteMemoryEntry(id: ChannelMemoryEntry.ID) async throws {
        try await simulateNetwork()
        guard let index = memory.firstIndex(where: { $0.id == id }) else {
            throw CreatorAPIError.notFound
        }
        memory.remove(at: index)
    }

    // MARK: Helpers

    /// Throws CancellationError if the calling task is cancelled (for
    /// example the screen went away), like a real request would.
    private func simulateNetwork() async throws {
        if latency > .zero {
            try await Task.sleep(for: latency)
        }
        try Task.checkCancellation()
    }

    /// Like the server, a link has to point at something that exists, so an
    /// id made on the phone (never sent) is refused.
    private func requireLinks(ideaID: Idea.ID?, scriptID: Script.ID?) throws {
        if let ideaID, !ideas.contains(where: { $0.id == ideaID }) {
            throw CreatorAPIError.invalid("That idea doesn't exist.")
        }
        if let scriptID, !scripts.contains(where: { $0.id == scriptID }) {
            throw CreatorAPIError.invalid("That script doesn't exist.")
        }
    }

    /// Mirrors the web app's rule: a title can't be blank.
    private nonisolated static func validatedTitle(_ title: String) throws -> String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw CreatorAPIError.invalid("Give it a title first.")
        }
        return trimmed
    }

    /// Bodies and memory entries can't be blank either.
    private nonisolated static func validatedText(_ text: String) throws -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw CreatorAPIError.invalid("Write something first.")
        }
        return trimmed
    }
}
