//
//  TeamDesk+Videos.swift
//  CreatorOS
//
//  The one place a video's Pipeline card and script are made, so every
//  screen follows the same rules:
//
//  - An idea has at most one card. Before making one, code looks for a card
//    already linked to the idea (or to its room), and two callers at once
//    share the same request.
//  - An idea has at most one script, by the same rules.
//  - A new script is linked to the idea's card and room, and the card is
//    made first if the idea has none.
//
//  Everything goes through CreatorAPI, so it works offline: the cached API
//  gives new records local ids and the queue sends them parents first.
//

import Foundation

extension TeamDesk {

    // MARK: Cards

    /// The idea's Pipeline card: the one it has, or a new one in the Idea
    /// stage. Never a second card for the same idea.
    @discardableResult
    func card(forIdea ideaID: Idea.ID, title: String, api: any CreatorAPI) async throws -> ContentItem {
        let key = resolvedID(ideaID, in: api)
        if let inFlight = cardsInFlight[key] {
            return try await inFlight.value
        }
        let task = Task { try await Self.findOrCreateCard(ideaID: key, title: title, api: api) }
        cardsInFlight[key] = task
        defer { cardsInFlight[key] = nil }
        let card = try await task.value
        changeCount += 1
        return card
    }

    /// "Add to Pipeline", for ideas saved before every idea got a card.
    /// Links the card to the idea's room too.
    @discardableResult
    func addToPipeline(_ idea: Idea, api: any CreatorAPI) async throws -> ContentItem {
        let ideaID = resolvedID(idea.id, in: api)
        let card = try await card(forIdea: ideaID, title: idea.title, api: api)
        if let room = try? await api.listRooms().first(where: { $0.ideaID == ideaID }) {
            _ = await link(room, script: nil, card: card, api: api)
        }
        return card
    }

    /// The card already linked to this idea, directly or through its room.
    nonisolated static func existingCard(forIdea ideaID: Idea.ID, in pipeline: [ContentItem], rooms: [VideoRoom]) -> ContentItem? {
        if let direct = pipeline.first(where: { $0.ideaId == ideaID }) { return direct }
        let roomCardIDs = Set(rooms.filter { $0.ideaID == ideaID }.compactMap(\.contentItemID))
        return pipeline.first { roomCardIDs.contains($0.id) }
    }

    private static func findOrCreateCard(ideaID: Idea.ID, title: String, api: any CreatorAPI) async throws -> ContentItem {
        let pipeline = try await api.listPipeline()
        let rooms = (try? await api.listRooms()) ?? []
        if let existing = existingCard(forIdea: ideaID, in: pipeline, rooms: rooms) {
            return existing
        }
        let script = try? await api.listScripts().first { $0.ideaId == ideaID }
        return try await api.createContentItem(title: title, ideaID: ideaID, scriptID: script?.id)
    }

    // MARK: Scripts

    /// "Start Script" for an idea: the idea's script if it has one, or a
    /// new one linked to the idea, its card (made now if missing) and its
    /// room.
    func startScript(for idea: Idea, api: any CreatorAPI) async throws -> Script {
        let ideaID = resolvedID(idea.id, in: api)
        if let inFlight = scriptsInFlight[ideaID] {
            return try await inFlight.value
        }
        let task = Task { () throws -> Script in
            if let existing = try await api.listScripts().first(where: { $0.ideaId == ideaID }) {
                return existing
            }
            let script = try await api.createScript(title: idea.title, ideaID: ideaID)
            let card = try? await card(forIdea: ideaID, title: idea.title, api: api)
            if let room = try? await api.listRooms().first(where: { $0.ideaID == ideaID }) {
                _ = await link(room, script: script, card: card, api: api)
            } else if let card {
                await link(card, ideaID: ideaID, script: script, api: api)
            }
            return script
        }
        scriptsInFlight[ideaID] = task
        defer { scriptsInFlight[ideaID] = nil }
        let script = try await task.value
        changeCount += 1
        return script
    }

    /// "Start Script" in a room. Through its idea when it has one;
    /// otherwise a script for the room alone, linked to its card.
    func startScript(in room: VideoRoom, api: any CreatorAPI) async throws -> Script {
        if let ideaID = room.ideaID,
           let idea = try? await api.listIdeas().first(where: { $0.id == resolvedID(ideaID, in: api) }) {
            return try await startScript(for: idea, api: api)
        }
        if let id = room.scriptID, let existing = try? await api.getScript(id: id) {
            return existing
        }
        let script = try await api.createScript(title: room.title, ideaID: nil)
        var card: ContentItem?
        if let cardID = room.contentItemID {
            card = try? await api.listPipeline().first { $0.id == resolvedID(cardID, in: api) }
        }
        _ = await link(room, script: script, card: card, api: api)
        changeCount += 1
        return script
    }

    /// "Start Script" for a Pipeline card with no room (Home's hero).
    /// Through its idea when it has one; otherwise a script linked to the
    /// card alone.
    func startScript(forCard card: ContentItem, api: any CreatorAPI) async throws -> Script {
        if let ideaID = card.ideaId,
           let idea = try? await api.listIdeas().first(where: { $0.id == resolvedID(ideaID, in: api) }) {
            return try await startScript(for: idea, api: api)
        }
        if let id = card.scriptId, let existing = try? await api.getScript(id: id) {
            return existing
        }
        let script = try await api.createScript(title: card.title, ideaID: nil)
        await link(card, ideaID: nil, script: script, api: api)
        changeCount += 1
        return script
    }

    /// Renames the video: its room and the idea it came from, so Ideas and
    /// the room always agree. The card keeps its own title (the pipeline
    /// API doesn't rename cards).
    func rename(_ room: VideoRoom, to title: String, api: any CreatorAPI) async throws -> VideoRoom {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != room.title else { return room }
        var renamed = room
        renamed.title = trimmed
        let saved = try await api.updateRoom(renamed)
        if let ideaID = room.ideaID,
           var idea = try? await api.listIdeas().first(where: { $0.id == resolvedID(ideaID, in: api) }),
           idea.title != trimmed {
            idea.title = trimmed
            _ = try? await api.updateIdea(idea)
        }
        changeCount += 1
        return saved
    }

    /// "Blank script" in the Scripts tab: no idea, card or room.
    func startBlankScript(api: any CreatorAPI) async throws -> Script {
        let script = try await api.createScript(title: Self.blankScriptTitle, ideaID: nil)
        changeCount += 1
        return script
    }

    static let blankScriptTitle = "Untitled Script"

    // MARK: Linking

    /// Fills in the room's missing links (never replaces one the creator
    /// already has), and links the card to the script. Returns the room as
    /// saved, or as it was if nothing changed or the save failed.
    func link(_ room: VideoRoom, script: Script?, card: ContentItem?, api: any CreatorAPI) async -> VideoRoom {
        var updated = room
        if updated.scriptID == nil, let script { updated.scriptID = script.id }
        if updated.contentItemID == nil, let card { updated.contentItemID = card.id }
        var result = room
        if updated != room, let saved = try? await api.updateRoom(updated) {
            changeCount += 1
            result = saved
        }
        if let card {
            await link(card, ideaID: room.ideaID, script: script, api: api)
        }
        return result
    }

    /// Links a card to the script, keeping the idea it has.
    private func link(_ card: ContentItem, ideaID: Idea.ID?, script: Script?, api: any CreatorAPI) async {
        guard let script, card.scriptId == nil else { return }
        _ = try? await api.linkContentItem(id: card.id, ideaID: card.ideaId ?? ideaID, scriptID: script.id)
    }
}
