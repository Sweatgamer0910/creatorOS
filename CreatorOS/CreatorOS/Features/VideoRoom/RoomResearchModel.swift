//
//  RoomResearchModel.swift
//  CreatorOS
//
//  One video room's research: its brief (and the Researcher's proposals),
//  research notes, and the activity of who did what. Reloads whenever the
//  TeamDesk finishes something for this room.
//

import Foundation

@Observable
@MainActor
final class RoomResearchModel {

    enum Phase: Equatable {
        case loading
        /// The idea has no room yet (saved before rooms existed).
        case noRoom
        case loaded
        case failed(String)
    }

    /// One line in the room's activity, newest first.
    struct ActivityItem: Identifiable {
        let id: String
        let teammate: Teammate
        let text: String
        let date: Date
        let isHandoff: Bool
    }

    /// What the room was opened from: an idea (Idea Lab), or the room
    /// itself (Home's standup, a reminder).
    enum Source: Hashable {
        case idea(Idea)
        case room(id: VideoRoom.ID, title: String)
    }

    let source: Source
    private(set) var phase: Phase = .loading
    private(set) var room: VideoRoom?
    private(set) var contributions: [Contribution] = []
    private(set) var handoffs: [Handoff] = []
    /// The script this room films, if one has been written.
    private(set) var script: Script?
    /// The video's Pipeline card, for its due date.
    private(set) var card: ContentItem?
    var errorMessage: String?
    /// The proposal skipped last: it can be brought back until the undo
    /// window closes, and only then is the room told.
    private(set) var skipped: Contribution?
    /// How long Undo stays. Tests shorten it.
    var undoWindow: Duration = Theme.Motion.undoWindow
    private var skipTask: Task<Void, Never>?

    private let api: any CreatorAPI
    private let engine: any TeamEngine
    private let desk: TeamDesk
    private let activitySeen: RoomActivitySeen
    /// When the creator last opened this room's activity.
    private(set) var activitySeenAt: Date?

    /// `desk` defaults to the shared one; a nil default (resolved here)
    /// keeps the main-actor singleton out of the default argument.
    init(
        source: Source, api: any CreatorAPI, engine: any TeamEngine, desk: TeamDesk? = nil,
        activitySeen: RoomActivitySeen = RoomActivitySeen()
    ) {
        self.source = source
        self.api = api
        self.engine = engine
        self.desk = desk ?? .shared
        self.activitySeen = activitySeen
    }

    convenience init(
        idea: Idea, api: any CreatorAPI, engine: any TeamEngine, desk: TeamDesk? = nil,
        activitySeen: RoomActivitySeen = RoomActivitySeen()
    ) {
        self.init(source: .idea(idea), api: api, engine: engine, desk: desk, activitySeen: activitySeen)
    }

    // MARK: The room in outline (RoomOutline)

    /// Proposals still waiting for a decision; a skip waiting out its Undo
    /// has already left.
    var openProposals: [Contribution] {
        contributions.filter { $0.status == .proposed && $0.id != skipped?.id }
    }

    func facts(takeCount: Int) -> RoomOutline.Facts? {
        room.map { RoomOutline.Facts(room: $0, script: script, takeCount: takeCount, proposals: openProposals) }
    }

    /// The section that belongs to the video's stage.
    func currentSection(takeCount: Int) -> RoomSection? {
        room.flatMap { RoomOutline.section(for: $0.stage, takeCount: takeCount) }
    }

    /// The teammate waiting on the creator, if any.
    func waiting(takeCount: Int) -> RoomOutline.Waiting? {
        RoomOutline.waiting(openProposals, current: currentSection(takeCount: takeCount))
    }

    /// The proposals behind the waiting line, in the order they were written.
    func proposals(for target: ContributionTarget) -> [Contribution] {
        openProposals.filter { $0.target == target }
    }

    /// The room's one next step (the same rule as Home's hero). Nil once
    /// the video is published.
    func nextStep(takeCount: Int) -> NextStep? {
        guard let room else { return nil }
        return NextStep.step(for: RoomOutline.video(room: room, card: card, script: script), takeCount: takeCount)
    }

    var hasNewActivity: Bool {
        RoomOutline.hasNewActivity(latest: activity.first?.date, seen: activitySeenAt)
    }

    /// The creator opened the activity: everything in it is seen.
    func markActivitySeen() {
        guard let room, let latest = activity.first?.date else { return }
        activitySeen.markSeen(room.id, at: latest)
        activitySeenAt = latest
    }

    /// Accepts any decision the waiting line opens, the way its section
    /// would. Throws so the deck can say what went wrong.
    func acceptDecision(_ contribution: Contribution) async throws {
        switch contribution.target {
        case .brief: try await accept(contribution)
        case .shotList: try await acceptShots(contribution)
        default: try await acceptPackaging(contribution)
        }
    }

    /// The room's title, or what it was opened with until it loads.
    var title: String {
        if let room { return room.title }
        return switch source {
        case .idea(let idea): idea.title
        case .room(_, let title): title
        }
    }

    var availability: TeamAvailability { engine.availability }
    var usesSampleAnswers: Bool { engine.usesSampleAnswers }

    /// The Researcher's job in progress in this room, if any.
    var work: TeamDesk.Work? { room.flatMap { desk.working[$0.id] } }
    var failure: String? { room.flatMap { desk.failures[$0.id] } }

    /// Brief proposals still waiting for a decision, newest first.
    var briefProposals: [Contribution] {
        contributions.filter { $0.target == .brief && $0.status == .proposed && $0.id != skipped?.id }.reversed()
    }

    /// The newest summary of the research notes.
    var latestSummary: Contribution? {
        contributions.last { $0.target == .researchNotes && $0.status != .dismissed }
    }

    var activity: [ActivityItem] {
        let proposals = contributions.map { contribution in
            ActivityItem(
                id: contribution.id,
                teammate: contribution.author,
                text: Self.describe(contribution),
                date: contribution.createdAt,
                isHandoff: false
            )
        }
        let passes = handoffs.map {
            ActivityItem(id: $0.id, teammate: $0.from, text: $0.summary, date: $0.createdAt, isHandoff: true)
        }
        return (proposals + passes).sorted { $0.date > $1.date }
    }

    private static func describe(_ contribution: Contribution) -> String {
        let what = switch contribution.target {
        case .researchNotes: "summarized the research notes"
        case .takes: "shared a take check"
        default: "proposed the \(contribution.target.label.lowercased())"
        }
        let isReport = contribution.target == .researchNotes || contribution.target == .takes
        let outcome = switch contribution.status {
        case .proposed: ""
        case .accepted: isReport ? ". You read it." : ". You accepted it."
        case .edited: ". You accepted it with edits."
        case .dismissed: ". You dismissed it."
        }
        return "\(contribution.author.roleName) \(what)\(outcome)"
    }

    // MARK: Loading

    func load() async {
        do {
            let rooms = try await api.listRooms()
            // Something made offline gets the server's id when it syncs;
            // follow it.
            let match: VideoRoom? = switch source {
            case .idea(let idea): rooms.first { $0.ideaID == resolvedID(idea.id, in: api) }
            case .room(let id, _): rooms.first { $0.id == resolvedID(id, in: api) }
            }
            guard let found = match else {
                if case .room = source {
                    phase = .failed("This room isn't available anymore.")
                    return
                }
                room = nil
                phase = .noRoom
                return
            }
            async let loadedContributions = api.listContributions(roomID: found.id)
            async let loadedHandoffs = api.listHandoffs(roomID: found.id)
            (contributions, handoffs) = try await (loadedContributions, loadedHandoffs)
            // A missing script isn't an error: the room just hasn't got one yet.
            script = try? await TeamDesk.script(for: found, api: api)
            card = try? await api.listPipeline().first { ProducerStandup.room(for: $0, in: [found]) != nil }
            activitySeenAt = activitySeen.seen(found.id)
            room = found
            phase = .loaded
        } catch is CancellationError {
            // The screen went away; keep what's shown.
        } catch {
            if phase == .loaded {
                errorMessage = ChannelMemoryModel.message(for: error)
            } else {
                phase = .failed(ChannelMemoryModel.message(for: error))
            }
        }
    }

    // MARK: Actions

    /// For ideas saved before rooms existed.
    func openRoom() async {
        guard case .idea(let idea) = source else { return }
        phase = .loading
        if await desk.openRoom(for: idea, api: api, engine: engine) == nil {
            phase = .failed("The video's room couldn't be created. Try again.")
            return
        }
        await load()
    }

    func askForBrief() { enqueue(.research(.brief)) }

    // MARK: Script

    private(set) var isStartingScript = false

    /// Starts the video's script, linked to the room and its card. Returns
    /// it for the editor to open, or nil (with the error shown) if it failed.
    func startScript() async -> Script? {
        guard let room, !isStartingScript else { return nil }
        isStartingScript = true
        defer { isStartingScript = false }
        do {
            let started = try await desk.startScript(in: room, api: api)
            await load()
            Haptics.success()
            return started
        } catch {
            errorMessage = ChannelMemoryModel.message(for: error)
            Haptics.error()
            return nil
        }
    }

    // MARK: Director

    func askForShots() {
        guard let room else { return }
        desk.enqueueShotList(roomID: room.id, api: api, engine: engine)
    }

    func acceptShots(_ contribution: Contribution, editedText: String? = nil) async throws {
        do {
            try await desk.acceptShots(contribution, editedText: editedText, api: api)
            await load()
        } catch {
            Haptics.error()
            throw error
        }
    }

    var shots: [Shot] { (room?.shotList ?? []).map(Shot.init(parsing:)) }

    /// The saved checklist, or (until the creator changes it) the one the
    /// rules build from the script and shot list.
    var checklist: [ChecklistItem] {
        if let saved = room?.filmingChecklist, !saved.isEmpty { return saved }
        return FilmingChecklist.items(script: script, shotLines: room?.shotList ?? []).map {
            ChecklistItem(id: "rule-\($0)", text: $0)
        }
    }

    /// True once the creator has changed the checklist. Until then it
    /// follows the rules on its own as the script and shots change.
    var isChecklistSaved: Bool { room?.filmingChecklist.isEmpty == false }

    /// Adds anything the rules now call for that isn't on the saved list,
    /// keeping the creator's own items and ticks.
    func rebuildChecklist() async {
        guard let saved = room?.filmingChecklist, !saved.isEmpty else { return }
        let existing = Set(saved.map(\.text))
        let added = FilmingChecklist.items(script: script, shotLines: room?.shotList ?? [])
            .filter { !existing.contains($0) }
            .map { ChecklistItem(text: $0) }
        guard !added.isEmpty else { return }
        await saveChecklist(saved + added)
    }

    func toggle(_ item: ChecklistItem) async {
        var items = checklist
        guard let index = items.firstIndex(where: { $0.id == item.id }) else { return }
        items[index].isDone.toggle()
        await saveChecklist(items)
    }

    func saveChecklist(_ items: [ChecklistItem]) async {
        guard var updated = room else { return }
        // Rule ids become real ones once saved.
        updated.filmingChecklist = items.map {
            $0.id.hasPrefix("rule-") ? ChecklistItem(text: $0.text, isDone: $0.isDone) : $0
        }
        await save(updated)
    }

    func saveShotList(_ lines: [String]) async {
        guard var updated = room else { return }
        updated.shotList = lines
        await save(updated)
    }

    /// Shows the change right away and puts it back if the save fails.
    /// Moves the video to another stage (its Pipeline card moves too).
    /// Shows the new stage at once; goes back if the save fails.
    /// Renames the video (room and idea). Throws so the rename prompt can
    /// say what went wrong.
    func rename(to title: String) async throws {
        guard let current = room else { return }
        do {
            room = try await desk.rename(current, to: title, api: api)
            Haptics.success()
        } catch {
            Haptics.error()
            throw error
        }
    }

    func moveStage(to stage: PipelineStatus) async {
        guard let current = room, current.stage != stage else { return }
        var optimistic = current
        optimistic.stage = stage
        room = optimistic
        do {
            room = try await desk.moveStage(of: current, to: stage, api: api)
            // The stage changed for real (DESIGN.md: a stage change is
            // `.selection`), so the haptic follows the save, not the tap.
            Haptics.selection()
        } catch {
            room = current
            errorMessage = ChannelMemoryModel.message(for: error)
            Haptics.error()
        }
    }

    private func save(_ updated: VideoRoom) async {
        let previous = room
        room = updated
        do {
            room = try await desk.saveRoom(updated, api: api)
        } catch {
            room = previous
            errorMessage = ChannelMemoryModel.message(for: error)
            Haptics.error()
        }
    }
    func summarizeNotes() { enqueue(.research(.summarizeNotes)) }
    func askForTitles() { enqueue(.packaging(.titles)) }
    func askForThumbnailBrief() { enqueue(.packaging(.thumbnailBrief)) }

    private func enqueue(_ job: TeamJob) {
        guard let room else { return }
        desk.enqueue(job, roomID: room.id, api: api, engine: engine)
    }

    /// Keeps a title, or makes a thumbnail brief the room's. Throws so an
    /// edit sheet can show the error itself.
    func acceptPackaging(_ contribution: Contribution, editedText: String? = nil) async throws {
        do {
            try await desk.acceptPackaging(contribution, editedText: editedText, api: api)
            await load()
        } catch {
            Haptics.error()
            throw error
        }
    }

    /// Packaging proposals waiting for a decision, oldest first (in the
    /// order they were written).
    /// Take Check summaries the creator hasn't read yet, newest first.
    var takeChecks: [Contribution] {
        contributions.filter { $0.target == .takes && $0.status == .proposed }.reversed()
    }

    /// Posts a Take Check summary to the room. Throws so the Take Check
    /// screen can say what went wrong.
    func sendTakeCheck(_ summary: NewContribution) async throws {
        _ = try await api.createContribution(summary)
        await load()
    }

    func packagingProposals(for target: ContributionTarget) -> [Contribution] {
        contributions.filter { $0.target == target && $0.status == .proposed && $0.id != skipped?.id }
    }

    // MARK: Skip, with Undo

    /// Sets a proposal aside at once; the room hears after the undo window.
    func skip(_ contribution: Contribution) {
        commitSkip()
        skipped = contribution
        skipTask = Task { [undoWindow] in
            try? await Task.sleep(for: undoWindow)
            guard !Task.isCancelled, skipped?.id == contribution.id else { return }
            commitSkip()
        }
    }

    func undoSkip() {
        skipTask?.cancel()
        skipped = nil
        Haptics.selection()
    }

    /// Makes the skip final now (a new skip, or leaving the room).
    func commitSkip() {
        guard let contribution = skipped else { return }
        skipTask?.cancel()
        // Stays hidden until the room confirms it, so it can't flash back.
        if let index = contributions.firstIndex(where: { $0.id == contribution.id }) {
            contributions[index].status = .dismissed
        }
        skipped = nil
        Task { await decide(contribution, status: .dismissed) }
    }

    /// Throws so the edit sheet can show the error itself.
    func accept(_ contribution: Contribution, editedBody: String? = nil) async throws {
        do {
            try await desk.acceptBrief(contribution, editedBody: editedBody, api: api)
            await load()
        } catch {
            Haptics.error()
            throw error
        }
    }

    func decide(_ contribution: Contribution, status: ContributionStatus) async {
        do {
            try await desk.decide(contribution, status: status, api: api)
            await load()
        } catch {
            errorMessage = ChannelMemoryModel.message(for: error)
            Haptics.error()
        }
    }
}
