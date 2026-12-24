//
//  CachedCreatorAPI.swift
//  CreatorOS
//
//  The CreatorAPI the app runs on. Reads come from the local store, so
//  screens open instantly and work with no signal. Writes save locally at
//  once, join the outgoing queue, and sync in the background:
//
//    1. pull: fetch each kind from the server and merge, last write wins
//       on `updatedAt` (LocalStore.merge);
//    2. push: send the queue, oldest first, and store what the server
//       returns (including the real id of anything created here).
//
//  Sync runs after an edit (shortly, so typing doesn't send every key),
//  when the network comes back, when the app becomes active, on pull to
//  refresh, and when a screen reads data that's more than a minute old.
//
//  With no `remote` (signed out), the store is the only copy: nothing is
//  queued for anywhere, and everything stays on this iPhone.
//
//  Channel numbers (dashboard, health score, insights, published videos)
//  aren't the creator's work and aren't cached: they come from
//  `passthrough` (the server, or sample data when signed out).
//

import Foundation
import Observation
import SwiftData

@MainActor
final class CachedCreatorAPI: CreatorAPI {

    let store: LocalStore
    /// The server. Nil when signed out.
    let remote: (any CreatorAPI)?
    private let passthrough: any CreatorAPI

    /// Data older than this is refreshed in the background when read.
    static let staleAfter: TimeInterval = 60
    /// How long after an edit the queue is sent.
    static let pushDelay: Duration = .seconds(1.5)

    private var isSyncing = false
    private var syncAgain = false
    private var pushTask: Task<Void, Never>?
    private var refreshTask: Task<Void, Never>?

    init(store: LocalStore, remote: (any CreatorAPI)?, passthrough: any CreatorAPI) {
        self.store = store
        self.remote = remote
        self.passthrough = passthrough
    }

    /// True when nothing leaves this iPhone (signed out).
    var isDeviceOnly: Bool { remote == nil }

    // MARK: Idea Lab

    func listIdeas() async throws -> [Idea] {
        try await ensurePulled(.idea)
        return store.values(.idea, as: Idea.self).sorted { $0.updatedAt > $1.updatedAt }
    }

    func createIdea(_ new: NewIdea) async throws -> Idea {
        let now = Date.now
        let idea = Idea(
            id: Self.newLocalID(),
            title: try RecordValidation.title(new.title),
            notes: new.notes,
            seriesId: new.seriesId,
            episodeNumber: new.episodeNumber,
            createdAt: now,
            updatedAt: now
        )
        store.saveLocal(idea, kind: .idea, id: idea.id, isNew: true)
        schedulePush()
        return idea
    }

    func updateIdea(_ idea: Idea) async throws -> Idea {
        guard var stored = store.value(.idea, id: idea.id, as: Idea.self) else { throw CreatorAPIError.notFound }
        stored.title = try RecordValidation.title(idea.title)
        stored.notes = idea.notes
        stored.seriesId = idea.seriesId
        stored.episodeNumber = idea.episodeNumber
        stored.updatedAt = .now
        store.saveLocal(stored, kind: .idea, id: stored.id, isNew: false)
        schedulePush()
        return stored
    }

    func deleteIdea(id: Idea.ID) async throws {
        guard store.value(.idea, id: id, as: Idea.self) != nil else { throw CreatorAPIError.notFound }
        store.deleteLocal(.idea, id: id)
        schedulePush()
    }

    func listSeries() async throws -> [Series] {
        try await ensurePulled(.series)
        return store.values(.series, as: Series.self)
    }

    // MARK: Script Studio

    func listScripts() async throws -> [Script] {
        try await ensurePulled(.script)
        return store.values(.script, as: Script.self).sorted { $0.updatedAt > $1.updatedAt }
    }

    func getScript(id: Script.ID) async throws -> Script {
        try await ensurePulled(.script)
        guard let script = store.value(.script, id: id, as: Script.self) else { throw CreatorAPIError.notFound }
        return script
    }

    func createScript(title: String, ideaID: Idea.ID?) async throws -> Script {
        let script = Script.empty(
            id: Self.newLocalID(), title: try RecordValidation.title(title), ideaId: ideaID.map(store.resolve)
        )
        store.saveLocal(script, kind: .script, id: script.id, isNew: true)
        schedulePush()
        return script
    }

    func updateScript(_ script: Script) async throws -> Script {
        guard store.value(.script, id: script.id, as: Script.self) != nil else { throw CreatorAPIError.notFound }
        // An editor opened before the script synced still has its local id.
        var stored = store.resolvingIDs(script, kind: .script)
        stored.title = try RecordValidation.title(script.title)
        stored.updatedAt = .now
        store.saveLocal(stored, kind: .script, id: stored.id, isNew: false)
        schedulePush()
        return stored
    }

    /// Deletes here and queues the delete. Its card and room stay: each
    /// loses the link, and that change is queued too, so they keep their
    /// stage, due date and work whichever reaches the server first.
    func deleteScript(id: Script.ID) async throws {
        let id = store.resolve(id)
        guard store.value(.script, id: id, as: Script.self) != nil else { throw CreatorAPIError.notFound }
        for var card in store.values(.contentItem, as: ContentItem.self) where card.scriptId == id {
            card.scriptId = nil
            store.saveLocal(card, kind: .contentItem, id: card.id, isNew: false)
        }
        for var room in store.values(.room, as: VideoRoom.self) where room.scriptID == id {
            room.scriptID = nil
            room.updatedAt = .now
            store.saveLocal(room, kind: .room, id: room.id, isNew: false)
        }
        store.deleteLocal(.script, id: id)
        schedulePush()
    }

    // MARK: Pipeline

    func listPipeline() async throws -> [ContentItem] {
        try await ensurePulled(.contentItem)
        return store.values(.contentItem, as: ContentItem.self)
    }

    func createContentItem(title: String, ideaID: Idea.ID?, scriptID: Script.ID?) async throws -> ContentItem {
        let item = ContentItem(
            id: Self.newLocalID(), title: try RecordValidation.title(title), status: .idea,
            ideaId: ideaID.map(store.resolve), scriptId: scriptID.map(store.resolve), updatedAt: .now
        )
        store.saveLocal(item, kind: .contentItem, id: item.id, isNew: true)
        schedulePush()
        return item
    }

    func moveContentItem(id: ContentItem.ID, to status: PipelineStatus) async throws -> ContentItem {
        guard var item = store.value(.contentItem, id: id, as: ContentItem.self) else { throw CreatorAPIError.notFound }
        item.status = status
        item.updatedAt = .now
        store.saveLocal(item, kind: .contentItem, id: item.id, isNew: false)
        schedulePush()
        return item
    }

    func setDueDate(id: ContentItem.ID, to date: Date?) async throws -> ContentItem {
        guard var item = store.value(.contentItem, id: id, as: ContentItem.self) else { throw CreatorAPIError.notFound }
        item.dueDate = date
        item.updatedAt = .now
        store.saveLocal(item, kind: .contentItem, id: item.id, isNew: false)
        schedulePush()
        return item
    }

    func updateContentItem(id: ContentItem.ID, status: PipelineStatus, dueDate: Date?) async throws -> ContentItem {
        guard var item = store.value(.contentItem, id: id, as: ContentItem.self) else { throw CreatorAPIError.notFound }
        item.status = status
        item.dueDate = dueDate
        item.updatedAt = .now
        store.saveLocal(item, kind: .contentItem, id: item.id, isNew: false)
        schedulePush()
        return item
    }

    /// Deletes here and queues the delete. The idea, script and room stay;
    /// a room linked to the card loses the link, and that change is queued
    /// too.
    func deleteContentItem(id: ContentItem.ID) async throws {
        let id = store.resolve(id)
        guard store.value(.contentItem, id: id, as: ContentItem.self) != nil else { throw CreatorAPIError.notFound }
        for var room in store.values(.room, as: VideoRoom.self) where room.contentItemID == id {
            room.contentItemID = nil
            room.updatedAt = .now
            store.saveLocal(room, kind: .room, id: room.id, isNew: false)
        }
        store.deleteLocal(.contentItem, id: id)
        schedulePush()
    }

    func linkContentItem(id: ContentItem.ID, ideaID: Idea.ID?, scriptID: Script.ID?) async throws -> ContentItem {
        guard var item = store.value(.contentItem, id: id, as: ContentItem.self) else { throw CreatorAPIError.notFound }
        item.ideaId = ideaID.map(store.resolve)
        item.scriptId = scriptID.map(store.resolve)
        item.updatedAt = .now
        store.saveLocal(item, kind: .contentItem, id: item.id, isNew: false)
        schedulePush()
        return item
    }

    // MARK: Channel numbers (not cached)

    func dashboardSnapshot() async throws -> DashboardSnapshot { try await passthrough.dashboardSnapshot() }
    func coachInsights() async throws -> [CoachInsight] { try await passthrough.coachInsights() }
    func healthScore() async throws -> HealthScore { try await passthrough.healthScore() }
    func listPublishedVideos() async throws -> [PublishedVideo] { try await passthrough.listPublishedVideos() }

    // MARK: Video Rooms

    func listRooms() async throws -> [VideoRoom] {
        try await ensurePulled(.room)
        return store.values(.room, as: VideoRoom.self).sorted { $0.updatedAt > $1.updatedAt }
    }

    func getRoom(id: VideoRoom.ID) async throws -> VideoRoom {
        try await ensurePulled(.room)
        guard let room = store.value(.room, id: store.resolve(id), as: VideoRoom.self) else {
            throw CreatorAPIError.notFound
        }
        return room
    }

    func createRoom(_ new: NewVideoRoom) async throws -> VideoRoom {
        let now = Date.now
        let room = VideoRoom(
            id: Self.newLocalID(),
            title: try RecordValidation.title(new.title),
            stage: new.stage,
            ideaID: new.ideaID.map(store.resolve),
            scriptID: new.scriptID.map(store.resolve),
            contentItemID: new.contentItemID.map(store.resolve),
            brief: new.brief,
            titleOptions: [],
            shotList: [],
            createdAt: now,
            updatedAt: now,
            researchNotes: new.researchNotes
        )
        store.saveLocal(room, kind: .room, id: room.id, isNew: true)
        schedulePush()
        return room
    }

    func updateRoom(_ room: VideoRoom) async throws -> VideoRoom {
        guard store.value(.room, id: room.id, as: VideoRoom.self) != nil else { throw CreatorAPIError.notFound }
        // A room loaded before it (or what it links to) synced keeps the
        // local ids; save it under the server's.
        var stored = store.resolvingIDs(room, kind: .room)
        stored.title = try RecordValidation.title(room.title)
        stored.updatedAt = .now
        store.saveLocal(stored, kind: .room, id: stored.id, isNew: false)
        schedulePush()
        return stored
    }

    func deleteRoom(id: VideoRoom.ID) async throws {
        guard store.value(.room, id: id, as: VideoRoom.self) != nil else { throw CreatorAPIError.notFound }
        // The server deletes a room's contributions and handoffs with it.
        store.removeWithoutSync(.contribution, parent: id)
        store.removeWithoutSync(.handoff, parent: id)
        store.deleteLocal(.room, id: id)
        TakeLibrary.library(for: store.owner).deleteTakes(for: id)
        schedulePush()
    }

    // MARK: Contributions

    func listContributions(roomID: VideoRoom.ID) async throws -> [Contribution] {
        try await ensurePulled(.room)
        try requireRoom(roomID)
        return store.values(.contribution, as: Contribution.self, parent: roomID).sorted { $0.createdAt < $1.createdAt }
    }

    func createContribution(_ new: NewContribution) async throws -> Contribution {
        try requireRoom(new.roomID)
        // Contribution's initializer applies the evidence rule to the labels.
        let contribution = Contribution(
            id: Self.newLocalID(),
            roomID: store.resolve(new.roomID),
            author: new.author,
            kind: new.kind,
            confidence: new.confidence,
            evidence: new.evidence,
            body: try RecordValidation.text(new.body),
            target: new.target,
            createdAt: .now
        )
        store.saveLocal(contribution, kind: .contribution, id: contribution.id, parent: contribution.roomID, isNew: true)
        schedulePush()
        return contribution
    }

    func updateContribution(_ contribution: Contribution) async throws -> Contribution {
        guard var stored = store.value(.contribution, id: contribution.id, as: Contribution.self) else {
            throw CreatorAPIError.notFound
        }
        // Only the creator's decision and wording change; who said it, the
        // labels and the evidence stay as they were proposed.
        stored.body = try RecordValidation.text(contribution.body)
        stored.status = contribution.status
        store.saveLocal(stored, kind: .contribution, id: stored.id, parent: stored.roomID, isNew: false)
        schedulePush()
        return stored
    }

    func deleteContribution(id: Contribution.ID) async throws {
        guard store.value(.contribution, id: id, as: Contribution.self) != nil else { throw CreatorAPIError.notFound }
        store.deleteLocal(.contribution, id: id)
        schedulePush()
    }

    // MARK: Handoffs

    func listHandoffs(roomID: VideoRoom.ID) async throws -> [Handoff] {
        try await ensurePulled(.room)
        try requireRoom(roomID)
        return store.values(.handoff, as: Handoff.self, parent: roomID).sorted { $0.createdAt < $1.createdAt }
    }

    func createHandoff(_ new: NewHandoff) async throws -> Handoff {
        try requireRoom(new.roomID)
        let handoff = Handoff(
            id: Self.newLocalID(), roomID: store.resolve(new.roomID),
            from: new.from, to: new.to, target: new.target, createdAt: .now
        )
        store.saveLocal(handoff, kind: .handoff, id: handoff.id, parent: handoff.roomID, isNew: true)
        schedulePush()
        return handoff
    }

    // MARK: Channel Memory

    func listMemory() async throws -> [ChannelMemoryEntry] {
        try await ensurePulled(.memory)
        return store.values(.memory, as: ChannelMemoryEntry.self).sorted { $0.createdAt < $1.createdAt }
    }

    func createMemoryEntry(_ new: NewMemoryEntry) async throws -> ChannelMemoryEntry {
        let entry = ChannelMemoryEntry(
            id: Self.newLocalID(),
            category: new.category,
            text: try RecordValidation.text(new.text),
            source: new.source,
            createdAt: .now
        )
        store.saveLocal(entry, kind: .memory, id: entry.id, isNew: true)
        schedulePush()
        return entry
    }

    func updateMemoryEntry(_ entry: ChannelMemoryEntry) async throws -> ChannelMemoryEntry {
        guard store.value(.memory, id: entry.id, as: ChannelMemoryEntry.self) != nil else { throw CreatorAPIError.notFound }
        var stored = entry
        stored.text = try RecordValidation.text(entry.text)
        store.saveLocal(stored, kind: .memory, id: stored.id, isNew: false)
        schedulePush()
        return stored
    }

    func deleteMemoryEntry(id: ChannelMemoryEntry.ID) async throws {
        guard store.value(.memory, id: id, as: ChannelMemoryEntry.self) != nil else { throw CreatorAPIError.notFound }
        store.deleteLocal(.memory, id: id)
        schedulePush()
    }

    // MARK: Sync

    /// Pulls everything, then sends the queue. Safe to call often: calls
    /// while a sync is running fold into one more pass. Failures (offline,
    /// server trouble) leave the queue for next time; nothing is lost.
    func sync() async {
        guard remote != nil else { return }
        guard !isSyncing else {
            syncAgain = true
            return
        }
        isSyncing = true
        defer { isSyncing = false }
        repeat {
            syncAgain = false
            do {
                try await pull(RecordKind.pulledKinds)
                try await push()
            } catch {
                // Offline, signed out or server trouble: try again on the
                // next trigger.
                return
            }
        } while syncAgain
    }

    /// Sends the queue only (after an edit).
    func pushNow() async {
        guard remote != nil, !isSyncing else { return }
        isSyncing = true
        defer { isSyncing = false }
        try? await push()
    }

    private func schedulePush() {
        guard remote != nil else { return }
        pushTask?.cancel()
        pushTask = Task { [weak self] in
            try? await Task.sleep(for: Self.pushDelay)
            guard !Task.isCancelled else { return }
            await self?.pushNow()
        }
    }

    /// The first read of a kind waits for the server (so a fresh sign-in
    /// doesn't flash empty screens). Later reads return what's stored and
    /// refresh in the background if it's getting old.
    private func ensurePulled(_ kind: RecordKind) async throws {
        guard remote != nil else { return }
        guard store.hasPulled(kind) else {
            try await pull([kind])
            return
        }
        if let last = store.lastPulled(kind), Date.now.timeIntervalSince(last) > Self.staleAfter, refreshTask == nil {
            refreshTask = Task { [weak self] in
                await self?.sync()
                self?.refreshTask = nil
            }
        }
    }

    private func requireRoom(_ id: VideoRoom.ID) throws {
        guard store.value(.room, id: id, as: VideoRoom.self) != nil else { throw CreatorAPIError.notFound }
    }

    // MARK: Pull

    private func pull(_ kinds: [RecordKind]) async throws {
        guard let remote else { return }
        for kind in kinds {
            try await pullOne(kind, from: remote)
            store.markPulled(kind)
        }
    }

    private func pullOne(_ kind: RecordKind, from remote: any CreatorAPI) async throws {
        switch kind {
        case .idea:
            store.merge(try await remote.listIdeas(), kind: .idea, id: \.id, updatedAt: \.updatedAt)
        case .series:
            store.merge(try await remote.listSeries(), kind: .series, id: \.id, updatedAt: { _ in nil })
        case .script:
            store.merge(try await remote.listScripts(), kind: .script, id: \.id, updatedAt: \.updatedAt)
        case .contentItem:
            store.merge(try await remote.listPipeline(), kind: .contentItem, id: \.id, updatedAt: \.updatedAt)
        case .room, .contribution, .handoff:
            let rooms = try await remote.listRooms()
            store.merge(rooms, kind: .room, id: \.id, updatedAt: \.updatedAt)
            for room in rooms {
                store.merge(
                    try await remote.listContributions(roomID: room.id), kind: .contribution,
                    id: \.id, updatedAt: { _ in nil }, parent: \.roomID, scope: room.id
                )
                store.merge(
                    try await remote.listHandoffs(roomID: room.id), kind: .handoff,
                    id: \.id, updatedAt: { _ in nil }, parent: \.roomID, scope: room.id
                )
            }
            store.markPulled(.contribution)
            store.markPulled(.handoff)
        case .memory:
            store.merge(try await remote.listMemory(), kind: .memory, id: \.id, updatedAt: { _ in nil })
        }
    }

    // MARK: Push

    /// Sends each queued change, parents before the records that link to
    /// them (LocalStore.pendingRecords). A change whose link still points
    /// at something not yet on the server waits for a later pass. A change
    /// the server refuses (invalid) stays queued with its reason; being
    /// offline or signed out stops the pass.
    private func push() async throws {
        guard let remote else { return }
        for record in store.pendingRecords() {
            // A record can be removed by an earlier change in this pass
            // (a deleted room takes its contributions).
            guard record.modelContext != nil, let change = record.pending else { continue }
            guard change == .delete || store.prepareLinks(of: record) else { continue }
            let version = record.localVersion
            do {
                try await send(record, change: change, version: version, to: remote)
            } catch CreatorAPIError.invalid(let reason) {
                store.markFailed(record, reason: reason)
            } catch CreatorAPIError.notFound {
                // Gone on the server (deleted elsewhere). Its delete is done;
                // an edit to it has nothing left to apply to.
                store.markDeleteSynced(record)
            }
        }
    }

    private func send(_ record: StoredRecord, change: PendingChange, version: Int, to remote: any CreatorAPI) async throws {
        let payload = record.payload
        switch (record.kind, change) {
        case (_, .delete):
            try await delete(record, from: remote)
            store.markDeleteSynced(record)

        case (.idea, .create):
            let idea = try decode(Idea.self, payload)
            let saved = try await remote.createIdea(NewIdea(
                title: idea.title, notes: idea.notes, seriesId: idea.seriesId, episodeNumber: idea.episodeNumber
            ))
            store.markSynced(record, as: saved, newID: saved.id, updatedAt: saved.updatedAt, sentVersion: version)
        case (.idea, .update):
            let saved = try await remote.updateIdea(try decode(Idea.self, payload))
            store.markSynced(record, as: saved, newID: nil, updatedAt: saved.updatedAt, sentVersion: version)

        case (.script, .create):
            let script = try decode(Script.self, payload)
            let saved = try await remote.createScript(title: script.title, ideaID: script.ideaId)
            store.markCreated(record, newID: saved.id)
            var final = saved
            if script.hasWriting {
                // Written before it synced: send the text under its new id.
                final = try await remote.updateScript(script.withID(saved.id))
            }
            store.markSynced(record, as: final, newID: nil, updatedAt: final.updatedAt, sentVersion: version)
        case (.script, .update):
            let saved = try await remote.updateScript(try decode(Script.self, payload))
            store.markSynced(record, as: saved, newID: nil, updatedAt: saved.updatedAt, sentVersion: version)

        case (.contentItem, .create):
            let item = try decode(ContentItem.self, payload)
            let saved = try await remote.createContentItem(title: item.title, ideaID: item.ideaId, scriptID: item.scriptId)
            store.markCreated(record, newID: saved.id)
            var final = saved
            if item.status != saved.status || item.dueDate != saved.dueDate {
                // Moved or dated before it synced.
                final = try await remote.updateContentItem(id: saved.id, status: item.status, dueDate: item.dueDate)
            }
            store.markSynced(record, as: final, newID: nil, updatedAt: final.updatedAt, sentVersion: version)
        case (.contentItem, .update):
            let item = try decode(ContentItem.self, payload)
            // Status and due date together, so a cleared date is sent as
            // null rather than left out (which would keep the old one).
            var saved = try await remote.updateContentItem(id: item.id, status: item.status, dueDate: item.dueDate)
            if saved.ideaId != item.ideaId || saved.scriptId != item.scriptId {
                saved = try await remote.linkContentItem(id: item.id, ideaID: item.ideaId, scriptID: item.scriptId)
            }
            store.markSynced(record, as: saved, newID: nil, updatedAt: saved.updatedAt, sentVersion: version)

        case (.room, .create):
            let room = try decode(VideoRoom.self, payload)
            let saved = try await remote.createRoom(NewVideoRoom(
                title: room.title, stage: room.stage, ideaID: room.ideaID, scriptID: room.scriptID,
                contentItemID: room.contentItemID, brief: room.brief, researchNotes: room.researchNotes
            ))
            // A room carries more than its create sends (titles, shot list,
            // checklist): send the rest straight away under its new id.
            let complete = VideoRoom(
                id: saved.id, title: room.title, stage: room.stage, ideaID: room.ideaID,
                scriptID: room.scriptID, contentItemID: room.contentItemID, brief: room.brief,
                titleOptions: room.titleOptions, shotList: room.shotList,
                createdAt: saved.createdAt, updatedAt: saved.updatedAt,
                researchNotes: room.researchNotes, thumbnailBrief: room.thumbnailBrief,
                filmingChecklist: room.filmingChecklist
            )
            store.markCreated(record, newID: saved.id)
            let updated = try await remote.updateRoom(complete)
            store.markSynced(record, as: updated, newID: nil, updatedAt: updated.updatedAt, sentVersion: version)
        case (.room, .update):
            let saved = try await remote.updateRoom(try decode(VideoRoom.self, payload))
            store.markSynced(record, as: saved, newID: nil, updatedAt: saved.updatedAt, sentVersion: version)

        case (.contribution, .create):
            let contribution = try decode(Contribution.self, payload)
            let saved = try await remote.createContribution(NewContribution(
                roomID: contribution.roomID, author: contribution.author, kind: contribution.kind,
                confidence: contribution.confidence, evidence: contribution.evidence,
                body: contribution.body, target: contribution.target
            ))
            store.markCreated(record, newID: saved.id)
            var final = saved
            if contribution.status != .proposed || contribution.body != saved.body {
                // Already decided here (accepted, edited): send that too.
                final.status = contribution.status
                final.body = contribution.body
                final = try await remote.updateContribution(final)
            }
            store.markSynced(record, as: final, newID: nil, updatedAt: nil, sentVersion: version)
        case (.contribution, .update):
            let saved = try await remote.updateContribution(try decode(Contribution.self, payload))
            store.markSynced(record, as: saved, newID: nil, updatedAt: nil, sentVersion: version)

        case (.handoff, .create):
            let handoff = try decode(Handoff.self, payload)
            let saved = try await remote.createHandoff(NewHandoff(
                roomID: handoff.roomID, from: handoff.from, to: handoff.to, target: handoff.target
            ))
            store.markSynced(record, as: saved, newID: saved.id, updatedAt: nil, sentVersion: version)

        case (.memory, .create):
            let entry = try decode(ChannelMemoryEntry.self, payload)
            let saved = try await remote.createMemoryEntry(NewMemoryEntry(
                category: entry.category, text: entry.text, source: entry.source
            ))
            store.markSynced(record, as: saved, newID: saved.id, updatedAt: nil, sentVersion: version)
        case (.memory, .update):
            let saved = try await remote.updateMemoryEntry(try decode(ChannelMemoryEntry.self, payload))
            store.markSynced(record, as: saved, newID: nil, updatedAt: nil, sentVersion: version)

        default:
            // Nothing the app can change locally maps here (series are
            // read-only).
            store.clearPending(record)
        }
    }

    private func delete(_ record: StoredRecord, from remote: any CreatorAPI) async throws {
        do {
            switch record.kind {
            case .idea: try await remote.deleteIdea(id: record.recordID)
            case .script: try await remote.deleteScript(id: record.recordID)
            case .room: try await remote.deleteRoom(id: record.recordID)
            case .contribution: try await remote.deleteContribution(id: record.recordID)
            case .memory: try await remote.deleteMemoryEntry(id: record.recordID)
            case .contentItem: try await remote.deleteContentItem(id: record.recordID)
            case .series, .handoff: break
            }
        } catch CreatorAPIError.notFound {
            // Already gone: that's what a delete wanted.
        }
    }

    private func decode<Value: Decodable>(_ type: Value.Type, _ data: Data) throws -> Value {
        guard let value = store.decodePayload(type, data) else { throw CreatorAPIError.unexpectedResponse }
        return value
    }

    // MARK: Helpers

    /// Ids for records made on this iPhone. The server replaces them when
    /// the record syncs.
    static func newLocalID() -> String { "local-\(UUID().uuidString.lowercased())" }
}

extension RecordKind {
    /// What a full sync pulls, in this order. Contributions and handoffs
    /// come with their rooms.
    static let pulledKinds: [RecordKind] = [.series, .idea, .script, .contentItem, .room, .memory]
}

/// Mirrors the web app's rules, so a change that would be refused later
/// is refused now, while the creator is still looking at it.
nonisolated enum RecordValidation {
    static func title(_ title: String) throws -> String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw CreatorAPIError.invalid("Give it a title first.") }
        return trimmed
    }

    static func text(_ text: String) throws -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw CreatorAPIError.invalid("Write something first.") }
        return trimmed
    }
}

/// The id a record has now: the server's, if it was made on this iPhone
/// and has synced since the caller got it.
@MainActor
func resolvedID(_ id: String, in api: any CreatorAPI) -> String {
    (api as? CachedCreatorAPI)?.store.resolve(id) ?? id
}

/// Whether this client keeps everything on the iPhone (signed out, or the
/// sample-data mock in previews).
@MainActor
func isDeviceOnly(_ api: any CreatorAPI) -> Bool {
    if api is MockCreatorAPI { return true }
    return (api as? CachedCreatorAPI)?.isDeviceOnly ?? false
}
