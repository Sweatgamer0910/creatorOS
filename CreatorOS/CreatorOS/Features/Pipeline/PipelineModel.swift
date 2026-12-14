//
//  PipelineModel.swift
//  CreatorOS
//
//  The Pipeline board: every video by stage, with its due date and links to
//  its idea, script and room. Moving a card updates the board right away
//  and rolls back if the save fails.
//

import Foundation

@Observable
@MainActor
final class PipelineModel {

    enum Phase: Equatable {
        case loading
        case loaded
        case failed(String)
    }

    private(set) var items: [ContentItem] = []
    private(set) var ideas: [Idea] = []
    private(set) var scripts: [Script] = []
    private(set) var series: [Series] = []
    /// Empty when the API doesn't serve rooms yet; cards then offer no room.
    private(set) var rooms: [VideoRoom] = []
    private(set) var phase: Phase = .loading
    var errorMessage: String?
    /// Goes up after every successful move, for the drop haptic.
    private(set) var moveCount = 0

    private let api: any CreatorAPI
    private var hasLoaded = false

    init(api: any CreatorAPI) {
        self.api = api
    }

    func loadIfNeeded() async {
        guard !hasLoaded else { return }
        await load()
    }

    func load() async {
        do {
            async let loadedItems = api.listPipeline()
            async let loadedIdeas = try? api.listIdeas()
            async let loadedScripts = try? api.listScripts()
            async let loadedSeries = try? api.listSeries()
            async let loadedRooms = try? api.listRooms()
            items = try await loadedItems
            ideas = await loadedIdeas ?? []
            scripts = await loadedScripts ?? []
            series = await loadedSeries ?? []
            rooms = await loadedRooms ?? []
            PerformanceMarks.firstContent()
            phase = .loaded
            hasLoaded = true
        } catch is CancellationError {
            // Pull to refresh or the screen went away; keep what's shown.
        } catch {
            let message = ChannelMemoryModel.message(for: error)
            if hasLoaded {
                errorMessage = message
            } else {
                phase = .failed(message)
            }
        }
    }

    // MARK: Columns

    /// One stage's cards: dated ones first (soonest, overdue first), then
    /// the rest by title.
    func items(in status: PipelineStatus) -> [ContentItem] {
        items
            .filter { $0.status == status }
            .sorted { lhs, rhs in
                switch (lhs.dueDate, rhs.dueDate) {
                case let (left?, right?): left < right
                case (.some, nil): true
                case (nil, .some): false
                case (nil, nil): lhs.title.localizedStandardCompare(rhs.title) == .orderedAscending
                }
            }
    }

    func item(id: ContentItem.ID) -> ContentItem? {
        items.first { $0.id == id }
    }

    // MARK: Links

    func idea(for item: ContentItem) -> Idea? {
        item.ideaId.flatMap { id in ideas.first { $0.id == id } }
    }

    func script(for item: ContentItem) -> Script? {
        item.scriptId.flatMap { id in scripts.first { $0.id == id } }
    }

    func script(id: Script.ID) -> Script? {
        scripts.first { $0.id == id }
    }

    /// The room for this card, directly or through its idea.
    func room(for item: ContentItem) -> VideoRoom? {
        ProducerStandup.room(for: item, in: rooms)
    }

    // MARK: Moving

    /// Moves a card to another stage. The board changes at once; if the
    /// save fails, the card goes back and the error is shown.
    func move(_ id: ContentItem.ID, to status: PipelineStatus) async {
        guard let index = items.firstIndex(where: { $0.id == id }), items[index].status != status else { return }
        let previous = items[index].status
        items[index].status = status
        do {
            let saved = try await api.moveContentItem(id: id, to: status)
            if let current = items.firstIndex(where: { $0.id == id }) {
                items[current] = saved
            }
            moveCount += 1
            // The Producer asks about it a week from today.
            if status == .published {
                PublishLog.shared.recordMove(toPublished: "item:\(saved.id)")
            }
            // The video's room moves with its card.
            await TeamDesk.shared.syncRoomStage(for: saved, api: api)
            rooms = (try? await api.listRooms()) ?? rooms
            // Due-date reminders read stages; keep them in step.
            await Reminders.shared.reschedule(using: api)
        } catch {
            if let current = items.firstIndex(where: { $0.id == id }) {
                items[current].status = previous
            }
            Haptics.error()
            errorMessage = ChannelMemoryModel.message(for: error)
        }
    }

    // MARK: Ideas and scripts

    func save(_ idea: Idea) async throws {
        let saved = try await api.updateIdea(idea)
        if let index = ideas.firstIndex(where: { $0.id == saved.id }) {
            ideas[index] = saved
        }
        Haptics.success()
    }

    func nextEpisode(in seriesId: Series.ID, excluding ideaId: Idea.ID) -> Int {
        let used = ideas
            .filter { $0.seriesId == seriesId && $0.id != ideaId }
            .compactMap(\.episodeNumber)
        return (used.max() ?? 0) + 1
    }

    func didSave(_ script: Script) {
        if let index = scripts.firstIndex(where: { $0.id == script.id }) {
            scripts[index] = script
        }
    }
}
