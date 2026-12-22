//
//  TeamDesk.swift
//  CreatorOS
//
//  Where teammates' room work is coordinated. Every saved idea gets a room
//  (from Idea Lab, the share sheet or Siri); the Researcher then drafts its
//  first brief and, when something was shared, summarizes the research
//  notes. The Packager writes titles and a thumbnail brief when asked.
//  Results are proposals: the creator decides, and code records it (for an
//  accepted brief, with a handoff to the Writer in the room's activity).
//
//  Jobs run one at a time, since the on-device model handles one request
//  well rather than several at once.
//

import Foundation

/// One teammate job in a room.
nonisolated enum TeamJob: Hashable, Sendable {
    case research(ResearchTask)
    case packaging(PackagingTask)
    /// Shots for one section of the room's script.
    case directing(ScriptSection)

    var teammate: Teammate {
        switch self {
        case .research: .researcher
        case .packaging: .packager
        case .directing: .director
        }
    }

    var target: ContributionTarget {
        switch self {
        case .research(let task): task.target
        case .packaging(let task): task.target
        case .directing: .shotList
        }
    }

    var activity: String {
        switch self {
        case .research(let task): task.activity
        case .packaging(let task): task.activity
        case .directing(let section): "planning shots for the \(section.title.lowercased())"
        }
    }

    /// What the presence pill names after the activity; nil when the
    /// activity already says it.
    var presenceTarget: ContributionTarget? {
        if case .directing = self { return nil }
        return target
    }
}

@Observable
@MainActor
final class TeamDesk {

    static let shared = TeamDesk()

    /// What a teammate is doing in a room right now, for presence.
    struct Work: Equatable {
        let job: TeamJob
        var partial: PartialDraft?

        var teammate: Teammate { job.teammate }
        var target: ContributionTarget { job.target }
    }

    private(set) var working: [VideoRoom.ID: Work] = [:]
    /// Why the last job in a room didn't finish, until the next one starts.
    private(set) var failures: [VideoRoom.ID: String] = [:]
    /// Goes up whenever a room's team work changes, so open screens reload.
    /// Set only here and in TeamDesk+Videos.swift.
    var changeCount = 0

    private var queue: Task<Void, Never>?
    /// A card or script being made for an idea, by resolved idea id, so two
    /// callers at once (the room opening and Start Script) share one.
    @ObservationIgnored var cardsInFlight: [Idea.ID: Task<ContentItem, Error>] = [:]
    @ObservationIgnored var scriptsInFlight: [Idea.ID: Task<Script, Error>] = [:]

    // MARK: Rooms for new ideas

    /// Creates the room for a newly saved idea, with anything that was
    /// shared alongside it as research notes, then queues the Researcher.
    /// The idea also gets its Pipeline card, in the Idea stage, linked to
    /// the room (TeamDesk+Videos.swift). An idea that already has a room
    /// keeps it, and gets its card if it has none. Returns nil if the room
    /// couldn't be created (the idea is still saved).
    @discardableResult
    func openRoom(
        for idea: Idea,
        notes: [ResearchNote] = [],
        api: any CreatorAPI,
        engine: any TeamEngine
    ) async -> VideoRoom? {
        let ideaID = resolvedID(idea.id, in: api)
        // A card failing to save (refused, say) doesn't stop the room.
        let card = try? await card(forIdea: ideaID, title: idea.title, api: api)
        if let existing = try? await api.listRooms().first(where: { $0.ideaID == ideaID }) {
            return await link(existing, script: nil, card: card, api: api)
        }
        let script = try? await api.listScripts().first { $0.ideaId == ideaID }
        guard let room = try? await api.createRoom(NewVideoRoom(
            title: idea.title,
            stage: card?.status ?? .idea,
            ideaID: ideaID,
            scriptID: script?.id,
            contentItemID: card?.id,
            researchNotes: notes
        )) else { return nil }
        changeCount += 1
        enqueue(.research(.brief), roomID: room.id, api: api, engine: engine)
        if !notes.isEmpty {
            enqueue(.research(.summarizeNotes), roomID: room.id, api: api, engine: engine)
        }
        return room
    }

    // MARK: Running jobs

    /// Queues one job. Skipped quietly when the team can't run; room
    /// screens show TeamUnavailableView instead of the missing work.
    func enqueue(_ job: TeamJob, roomID: VideoRoom.ID, api: any CreatorAPI, engine: any TeamEngine) {
        guard engine.availability.isReady else { return }
        let previous = queue
        queue = Task {
            await previous?.value
            await self.run(job, roomID: roomID, api: api, engine: engine)
        }
    }

    private func run(_ job: TeamJob, roomID: VideoRoom.ID, api: any CreatorAPI, engine: any TeamEngine) async {
        working[roomID] = Work(job: job)
        failures[roomID] = nil
        defer {
            working[roomID] = nil
            changeCount += 1
        }
        do {
            let events: AsyncThrowingStream<DraftEvent, Error>
            switch job {
            case .research(let task):
                let context = try await Self.researchContext(for: roomID, api: api)
                events = engine.research(ResearchRequest(roomID: roomID, task: task, context: context))
            case .packaging(let task):
                let context = try await Self.packagingContext(for: roomID, api: api)
                events = engine.package(PackagingRequest(roomID: roomID, task: task, context: context))
            case .directing(let section):
                // A section with no text has nothing to film yet.
                guard let context = try await Self.directorContext(for: roomID, section: section, api: api) else { return }
                events = engine.direct(DirectorRequest(roomID: roomID, context: context))
            }
            for try await event in events {
                switch event {
                case .partial(let partial):
                    working[roomID]?.partial = partial
                case .completed(let contribution):
                    _ = try await api.createContribution(contribution)
                }
            }
        } catch {
            guard !(error is CancellationError) else { return }
            failures[roomID] = ChannelMemoryModel.message(for: error)
        }
    }

    // MARK: Context, gathered fresh by code for every job

    private static func room(_ roomID: VideoRoom.ID, api: any CreatorAPI) async throws -> VideoRoom {
        guard let room = try await api.listRooms().first(where: { $0.id == roomID }) else {
            throw CreatorAPIError.notFound
        }
        return room
    }

    /// The idea, Channel Memory, the published titles listPastTitles uses,
    /// and the room's notes.
    private static func researchContext(for roomID: VideoRoom.ID, api: any CreatorAPI) async throws -> ResearchContext {
        let room = try await room(roomID, api: api)
        let idea = try? await api.listIdeas().first { $0.id == room.ideaID }
        let data = TeamReadOnlyData(api: api)
        return ResearchContext(
            ideaTitle: idea?.title ?? room.title,
            ideaNotes: idea?.notes ?? "",
            memory: (try? await data.memory()) ?? [],
            pastTitles: (try? await data.pastTitles(limit: 15)) ?? [],
            notes: room.researchNotes
        )
    }

    /// The room's title and brief, Channel Memory, the creator's published
    /// titles (their style) and the titles already kept.
    private static func packagingContext(for roomID: VideoRoom.ID, api: any CreatorAPI) async throws -> PackagingContext {
        let room = try await room(roomID, api: api)
        let data = TeamReadOnlyData(api: api)
        return PackagingContext(
            roomTitle: room.title,
            brief: room.brief,
            memory: (try? await data.memory()) ?? [],
            pastTitles: (try? await data.pastTitles(limit: 15)) ?? [],
            keptTitles: room.titleOptions
        )
    }

    /// The script the room films: the one linked to the room, or else the
    /// one written for the room's idea.
    static func script(for room: VideoRoom, api: any CreatorAPI) async throws -> Script? {
        if let id = room.scriptID {
            return try await api.getScript(id: id)
        }
        guard let ideaID = room.ideaID else { return nil }
        return try await api.listScripts().first { $0.ideaId == ideaID }
    }

    /// One section's beats, numbered by code, plus the brief and the
    /// Format and Avoid lines of Channel Memory. Nil when the section is empty.
    private static func directorContext(
        for roomID: VideoRoom.ID, section: ScriptSection, api: any CreatorAPI
    ) async throws -> DirectorContext? {
        let room = try await room(roomID, api: api)
        guard let script = try await script(for: room, api: api) else { return nil }
        let beats = ScriptBeat.beats(of: section, in: script)
        guard !beats.isEmpty else { return nil }
        return DirectorContext(
            title: room.title,
            brief: room.brief,
            memory: (try? await TeamReadOnlyData(api: api).memory()) ?? [],
            section: section,
            beats: Array(beats.prefix(DirectorPrompt.maxBeats))
        )
    }

    /// Asks the Director for every section of the script, one at a time.
    func enqueueShotList(roomID: VideoRoom.ID, api: any CreatorAPI, engine: any TeamEngine) {
        for section in ScriptSection.allCases {
            enqueue(.directing(section), roomID: roomID, api: api, engine: engine)
        }
    }

    // MARK: The creator decides

    /// Adds the Director's shots (as proposed, or as edited) to the room's
    /// shot list.
    func acceptShots(_ contribution: Contribution, editedText: String? = nil, api: any CreatorAPI) async throws {
        var room = try await Self.room(contribution.roomID, api: api)
        let text = editedText ?? contribution.body
        let lines = text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        room.shotList.append(contentsOf: lines.filter { !room.shotList.contains($0) })
        _ = try await api.updateRoom(room)
        try await record(contribution, body: lines.joined(separator: "\n"), edited: editedText != nil, api: api)
        changeCount += 1
    }

    /// Moves a room to another stage, and its Pipeline card with it, so the
    /// room and the board never disagree. The card is found through the
    /// room's link, or through its idea.
    func moveStage(of room: VideoRoom, to stage: PipelineStatus, api: any CreatorAPI) async throws -> VideoRoom {
        var updated = room
        updated.stage = stage
        let stored = try await api.updateRoom(updated)
        let pipeline = (try? await api.listPipeline()) ?? []
        if let item = pipeline.first(where: { ProducerStandup.room(for: $0, in: [stored]) != nil }),
           item.status != stage {
            _ = try await api.moveContentItem(id: item.id, to: stage)
        }
        changeCount += 1
        await Reminders.shared.reschedule(using: api)
        return stored
    }

    /// The other direction: a card moved on the Pipeline board takes its
    /// room along. Quietly skipped when there's no room (or no rooms API).
    func syncRoomStage(for item: ContentItem, api: any CreatorAPI) async {
        guard let rooms = try? await api.listRooms(),
              var room = ProducerStandup.room(for: item, in: rooms),
              room.stage != item.status else { return }
        room.stage = item.status
        if (try? await api.updateRoom(room)) != nil {
            changeCount += 1
        }
    }

    /// Saves the creator's own changes to the room (shot list, checklist).
    func saveRoom(_ room: VideoRoom, api: any CreatorAPI) async throws -> VideoRoom {
        let stored = try await api.updateRoom(room)
        changeCount += 1
        return stored
    }

    /// Makes the brief the room's brief (as proposed, or as the creator
    /// edited it), records the decision, and hands the brief to the Writer.
    func acceptBrief(_ contribution: Contribution, editedBody: String? = nil, api: any CreatorAPI) async throws {
        var room = try await Self.room(contribution.roomID, api: api)
        let text = (editedBody ?? contribution.body).trimmingCharacters(in: .whitespacesAndNewlines)
        room.brief = text
        _ = try await api.updateRoom(room)
        try await record(contribution, body: text, edited: editedBody != nil, api: api)

        // Posted by code on the creator's decision, never by the model.
        _ = try await api.createHandoff(NewHandoff(
            roomID: room.id, from: .researcher, to: .writer, target: .brief
        ))
        changeCount += 1
    }

    /// Keeps a title (added to the room's title options) or makes a
    /// thumbnail brief the room's, as proposed or as edited.
    func acceptPackaging(_ contribution: Contribution, editedText: String? = nil, api: any CreatorAPI) async throws {
        var room = try await Self.room(contribution.roomID, api: api)
        let body: String
        switch contribution.target {
        case .titleOptions:
            let title = (editedText ?? PackagingText.title(from: contribution.body))
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if !room.titleOptions.contains(title) { room.titleOptions.append(title) }
            body = editedText.map { PackagingText.titleBody(title: $0, reason: "") } ?? contribution.body
        default:
            let text = (editedText ?? contribution.body).trimmingCharacters(in: .whitespacesAndNewlines)
            room.thumbnailBrief = text
            body = text
        }
        _ = try await api.updateRoom(room)
        try await record(contribution, body: body, edited: editedText != nil, api: api)
        changeCount += 1
    }

    /// Dismiss a proposal, or mark a summary as read ("Got It").
    func decide(_ contribution: Contribution, status: ContributionStatus, api: any CreatorAPI) async throws {
        var decided = contribution
        decided.status = status
        _ = try await api.updateContribution(decided)
        changeCount += 1
    }

    private func record(_ contribution: Contribution, body: String, edited: Bool, api: any CreatorAPI) async throws {
        var decided = contribution
        decided.body = body
        decided.status = edited ? .edited : .accepted
        _ = try await api.updateContribution(decided)
    }
}
