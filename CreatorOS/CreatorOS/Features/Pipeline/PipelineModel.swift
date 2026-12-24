//
//  PipelineModel.swift
//  CreatorOS
//
//  The Pipeline: every video by stage (the Board) or by date (the
//  Schedule), with its due date, what it's missing, and links to its idea,
//  script and room. Moving a card updates the board right away, rolls back
//  if the save fails, and can be undone for a few seconds. Removing one
//  takes the card off the Pipeline and leaves its idea, script and room.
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
    /// The last move, while it can still be taken back.
    private(set) var recentMove: RecentMove?
    /// Each unpublished card's video (with its room and script), for what
    /// it's missing. Rebuilt whenever the board changes.
    private(set) var videos: [ContentItem.ID: NextStep.Video] = [:]

    struct RecentMove: Equatable {
        let id: ContentItem.ID
        let title: String
        let from: PipelineStatus
        let to: PipelineStatus

        var message: String { "“\(title)” moved to \(to.label)." }
    }

    private var undoExpiry: Task<Void, Never>?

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
            rebuildVideos()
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

    /// How many videos sit at each stage.
    var counts: [PipelineStatus: Int] { PipelineSchedule.counts(items) }

    /// The Schedule: dated videos grouped by when they're due.
    func schedule(now: Date = .now) -> [PipelineSchedule.Section] {
        PipelineSchedule.sections(items, now: now)
    }

    /// What the card is missing, in a few words ("Needs an intro"). Nil
    /// when published, or for a card the model can't place.
    func missing(for item: ContentItem, takeCount: (VideoRoom.ID) -> Int) -> String? {
        guard let video = videos[item.id] else { return nil }
        let takes = video.room.map { takeCount($0.id) } ?? 0
        return PipelineSchedule.missing(NextStep.step(for: video, takeCount: takes))
    }

    private func rebuildVideos() {
        let all = NextStep.videos(pipeline: items, rooms: rooms, scripts: scripts, ideas: ideas)
        videos = Dictionary(all.compactMap { video in video.item.map { ($0.id, video) } }, uniquingKeysWith: { first, _ in first })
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

    /// The card's room, or (for an idea without one) the room screen's
    /// offer to open one.
    func roomDestination(for item: ContentItem) -> StandupDestination? {
        if let room = room(for: item) {
            return .room(id: room.id, title: room.title)
        }
        return idea(for: item).map { .idea($0) }
    }

    /// Where tapping the video goes: its room, else its script. Nil for a
    /// card linked to neither.
    func route(for item: ContentItem) -> PipelineRoute? {
        if let room = roomDestination(for: item) { return .room(room) }
        return script(for: item).map { .script($0.id) }
    }

    // MARK: Moving

    /// Moves a card to another stage. The board changes at once; if the
    /// save fails, the card goes back and the error is shown. A move can
    /// be undone for a few seconds (`undoMove`).
    func move(_ id: ContentItem.ID, to status: PipelineStatus, offeringUndo: Bool = true) async {
        guard let index = items.firstIndex(where: { $0.id == id }), items[index].status != status else { return }
        let previous = items[index].status
        items[index].status = status
        rebuildVideos()
        if offeringUndo {
            offerUndo(RecentMove(id: id, title: items[index].title, from: previous, to: status))
        } else {
            endUndo()
        }
        do {
            let saved = try await api.moveContentItem(id: id, to: status)
            if let current = items.firstIndex(where: { $0.id == id }) {
                items[current] = saved
            }
            rebuildVideos()
            moveCount += 1
            // The Producer asks about it a week from today.
            if status == .published {
                PublishLog.shared.recordMove(toPublished: "item:\(saved.id)")
            }
            // The video's room moves with its card.
            await TeamDesk.shared.syncRoomStage(for: saved, api: api)
            rooms = (try? await api.listRooms()) ?? rooms
            rebuildVideos()
            // Due-date reminders read stages; keep them in step.
            await Reminders.shared.reschedule(using: api)
        } catch {
            if let current = items.firstIndex(where: { $0.id == id }) {
                items[current].status = previous
            }
            rebuildVideos()
            if recentMove?.id == id { endUndo() }
            Haptics.error()
            errorMessage = ChannelMemoryModel.message(for: error)
        }
    }

    /// Takes the last move back, while its few seconds last.
    func undoMove() async {
        guard let move = recentMove else { return }
        endUndo()
        await self.move(move.id, to: move.from, offeringUndo: false)
    }

    /// Ends the undo window early (the screen went away, or another
    /// decision came).
    func endUndo() {
        undoExpiry?.cancel()
        undoExpiry = nil
        recentMove = nil
    }

    private func offerUndo(_ move: RecentMove) {
        undoExpiry?.cancel()
        recentMove = move
        undoExpiry = Task { [weak self] in
            try? await Task.sleep(for: Theme.Motion.undoWindow)
            guard !Task.isCancelled, let self, self.recentMove == move else { return }
            self.recentMove = nil
        }
    }

    // MARK: Removing

    /// Takes a card off the Pipeline. Its idea, script and room stay. The
    /// card leaves the board at once and comes back if the delete fails.
    func remove(_ id: ContentItem.ID) async {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        let removed = items.remove(at: index)
        if recentMove?.id == id { endUndo() }
        rebuildVideos()
        do {
            try await api.deleteContentItem(id: id)
            Haptics.success()
            rooms = (try? await api.listRooms()) ?? rooms
            rebuildVideos()
            // Its reminders go with it.
            await Reminders.shared.reschedule(using: api)
        } catch {
            items.insert(removed, at: min(index, items.count))
            rebuildVideos()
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
        rebuildVideos()
    }
}
