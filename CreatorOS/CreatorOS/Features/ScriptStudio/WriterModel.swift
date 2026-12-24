//
//  WriterModel.swift
//  CreatorOS
//
//  The Writer inside Script Studio. Runs one small job at a time, streams
//  it into place on the page, and keeps each result as a proposal. The
//  creator's text changes only when they tap Accept (or Edit, which pulls
//  the draft into the page to change it). Notes never change the text.
//  Accept, Got It and Dismiss can be undone for a few seconds; the room
//  hears about a decision once that window closes.
//

import Foundation

@Observable
@MainActor
final class WriterModel {

    struct Proposal: Identifiable {
        var contribution: Contribution
        let task: WriterTask
        /// False when the video's room couldn't be reached: the proposal
        /// lives only on this screen, and says so.
        let isSaved: Bool

        var id: Contribution.ID { contribution.id }
    }

    /// The job being written right now.
    struct InFlight {
        let task: WriterTask
        var partial: PartialDraft?
    }

    private(set) var proposals: [Proposal] = []
    private(set) var inFlight: InFlight?
    private(set) var availability: TeamAvailability
    var errorMessage: String?

    private let editor: ScriptEditorModel
    private let api: any CreatorAPI
    private let engine: any TeamEngine
    private var room: VideoRoom?
    private var memory: [ChannelMemoryEntry] = []
    private var runTask: Task<Void, Never>?

    /// Stands in for the room when it can't be reached.
    private static let localRoomID = "local"

    init(editor: ScriptEditorModel, api: any CreatorAPI, engine: any TeamEngine) {
        self.editor = editor
        self.api = api
        self.engine = engine
        availability = engine.availability
    }

    var usesSampleAnswers: Bool { engine.usesSampleAnswers }
    var isBusy: Bool { inFlight != nil }

    func refreshAvailability() {
        availability = engine.availability
    }

    func proposals(for section: ScriptSection) -> [Proposal] {
        proposals.filter { $0.task.section == section }
    }

    func inFlight(for section: ScriptSection) -> InFlight? {
        inFlight.flatMap { $0.task.section == section ? $0 : nil }
    }

    // MARK: Running a job

    func run(_ task: WriterTask) {
        refreshAvailability()
        guard !isBusy, availability.isReady else { return }
        errorMessage = nil
        inFlight = InFlight(task: task)
        runTask = Task { await perform(task) }
    }

    func stop() {
        runTask?.cancel()
    }

    private func perform(_ task: WriterTask) async {
        defer { inFlight = nil }
        await prepareContext()
        let request = WriterRequest(
            roomID: room?.id ?? Self.localRoomID,
            task: task,
            // The editor as it is now, including anything not yet saved.
            context: WriterContext(script: editor.draft, brief: room?.brief ?? "", memory: memory)
        )
        do {
            for try await event in engine.write(request) {
                switch event {
                case .partial(let partial):
                    inFlight?.partial = partial
                case .completed(let contribution):
                    await store(contribution, task: task)
                }
            }
        } catch {
            // Stopping isn't an error.
            guard !Task.isCancelled, !(error is CancellationError) else { return }
            errorMessage = ChannelMemoryModel.message(for: error)
            Haptics.error()
        }
    }

    /// Fresh Channel Memory every time (it may have changed in Settings),
    /// and the room for this script, created if it doesn't exist yet.
    /// Either can fail; the Writer still works from what's on the page.
    private func prepareContext() async {
        if let latest = try? await api.listMemory() {
            memory = latest
        }
        if room == nil {
            room = try? await findOrCreateRoom()
        }
    }

    private func findOrCreateRoom() async throws -> VideoRoom {
        let script = editor.draft
        if let existing = try await api.listRooms().first(where: { $0.scriptID == script.id }) {
            return existing
        }
        let title = script.title.trimmingCharacters(in: .whitespacesAndNewlines)
        return try await api.createRoom(NewVideoRoom(
            title: title.isEmpty ? "Untitled video" : title,
            stage: .scripted,
            ideaID: script.ideaId,
            scriptID: script.id
        ))
    }

    private func store(_ new: NewContribution, task: WriterTask) async {
        if room != nil, let saved = try? await api.createContribution(new) {
            proposals.append(Proposal(contribution: saved, task: task, isSaved: true))
            return
        }
        let local = Contribution(
            id: "local-\(UUID().uuidString)",
            roomID: new.roomID,
            author: new.author,
            kind: new.kind,
            confidence: new.confidence,
            evidence: new.evidence,
            body: new.body,
            target: new.target,
            createdAt: .now
        )
        proposals.append(Proposal(contribution: local, task: task, isSaved: false))
    }

    // MARK: The creator decides

    /// The last Accept, Got It or Dismiss, which can be taken back until
    /// the undo window closes. Only then does the room hear about it.
    struct Decision: Equatable {
        let proposalID: Proposal.ID
        let status: ContributionStatus
        /// What Accept changed on the page, to put back on Undo.
        let applied: ScriptReview.Applied?
        /// Other hooks set aside when one was used; Undo brings them back.
        let alsoDismissed: [Proposal.ID]
    }

    private(set) var recent: Decision?
    /// How long Undo stays. Tests shorten it.
    var undoWindow: Duration = Theme.Motion.undoWindow
    private var commitTask: Task<Void, Never>?

    /// Proposals still waiting for the creator, in the order they came.
    var pending: [Proposal] { proposals.filter { $0.contribution.status == .proposed } }

    func pending(for section: ScriptSection) -> [Proposal] {
        pending.filter { $0.task.section == section }
    }

    /// The alternate hooks still waiting, for the hooks deck.
    var hookOptions: [Proposal] { pending.filter { $0.task == .alternateHooks } }

    /// For the page's order and its one amber button.
    var reviewDrafts: [ScriptReview.WriterDraft] {
        pending.map {
            ScriptReview.WriterDraft(
                id: $0.id, section: $0.task.section,
                isNote: $0.task.isNote, isHookOption: $0.task == .alternateHooks
            )
        }
    }

    func proposal(_ id: Proposal.ID) -> Proposal? {
        proposals.first { $0.id == id }
    }

    /// Puts the draft into the script (a note changes nothing: "Got It").
    /// Using one hook sets the other hooks aside too.
    func accept(_ proposal: Proposal) {
        var applied: ScriptReview.Applied?
        if !proposal.task.isNote {
            guard let change = apply(proposal, forEditing: false) else { return }
            applied = change
        }
        var others: [Proposal.ID] = []
        if proposal.task == .alternateHooks {
            others = hookOptions.map(\.id).filter { $0 != proposal.id }
            others.forEach { setLocalStatus(.dismissed, for: $0) }
        }
        decide(Decision(proposalID: proposal.id, status: .accepted, applied: applied, alsoDismissed: others))
    }

    /// Pulls the draft into the page and brings that section into focus,
    /// so the creator can change it there. Final at once: the text is
    /// theirs now, and the keyboard's Undo covers it.
    func edit(_ proposal: Proposal) {
        guard !proposal.task.isNote, apply(proposal, forEditing: true) != nil else { return }
        commitRecent()
        setLocalStatus(.edited, for: proposal.id)
        send(proposal.id)
        editor.focus(on: proposal.task.section)
    }

    func dismiss(_ proposal: Proposal) {
        decide(Decision(proposalID: proposal.id, status: .dismissed, applied: nil, alsoDismissed: []))
    }

    /// Takes back the last decision. An Accept comes out of the page only
    /// if that text hasn't been changed since.
    func undo() {
        guard let decision = recent else { return }
        if let applied = decision.applied {
            let keyPath = applied.section.text
            guard let restored = ScriptReview.undo(applied, current: editor.draft[keyPath: keyPath]) else {
                errorMessage = "You've changed that text since, so Undo can't take the draft back out without losing your edits. Use the keyboard's Undo instead."
                Haptics.error()
                return
            }
            editor.draft[keyPath: keyPath] = restored
        }
        commitTask?.cancel()
        recent = nil
        setLocalStatus(.proposed, for: decision.proposalID)
        decision.alsoDismissed.forEach { setLocalStatus(.proposed, for: $0) }
        Haptics.selection()
    }

    /// Makes the last decision final now (leaving the screen, or a new one).
    func commitRecent() {
        guard let decision = recent else { return }
        commitTask?.cancel()
        recent = nil
        send(decision.proposalID)
        decision.alsoDismissed.forEach(send)
    }

    private func decide(_ decision: Decision) {
        commitRecent()
        setLocalStatus(decision.status, for: decision.proposalID)
        recent = decision
        commitTask = Task { [undoWindow] in
            try? await Task.sleep(for: undoWindow)
            guard !Task.isCancelled, recent == decision else { return }
            commitRecent()
        }
    }

    /// Returns what changed, or nil (and explains) when it can't be
    /// applied safely.
    private func apply(_ proposal: Proposal, forEditing: Bool) -> ScriptReview.Applied? {
        let keyPath = proposal.task.section.text
        let current = editor.draft[keyPath: keyPath]
        let draft = proposal.contribution.body
        let updated: String

        switch proposal.task {
        case .alternateHooks, .matchStyle:
            // Both replace the whole section.
            updated = draft
        case .tighten(_, let paragraph), .fixLine(_, let paragraph, _):
            if let range = current.range(of: paragraph) {
                updated = current.replacingCharacters(in: range, with: draft)
            } else if forEditing {
                updated = Self.appending(draft, to: current)
            } else {
                errorMessage = "That text changed after the Writer read it, so Accept can't swap it in safely. Tap Edit to add the draft below your text instead."
                Haptics.error()
                return nil
            }
        default:
            updated = Self.appending(draft, to: current)
        }
        editor.draft[keyPath: keyPath] = updated
        return ScriptReview.Applied(section: proposal.task.section, before: current, after: updated)
    }

    private static func appending(_ addition: String, to text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? addition : "\(trimmed)\n\n\(addition)"
    }

    private func setLocalStatus(_ status: ContributionStatus, for id: Proposal.ID) {
        guard let index = proposals.firstIndex(where: { $0.id == id }) else { return }
        proposals[index].contribution.status = status
    }

    /// Tells the room. Best effort: the script already reflects the
    /// decision, and the room's record catching up later is harmless.
    private func send(_ id: Proposal.ID) {
        guard let proposal = proposal(id), proposal.isSaved else { return }
        let contribution = proposal.contribution
        Task { _ = try? await api.updateContribution(contribution) }
    }
}
