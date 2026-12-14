//
//  WriterModel.swift
//  CreatorOS
//
//  The Writer inside Script Studio. Runs one small job at a time, streams
//  it into the margin, and keeps each result as a proposal. The creator's
//  text changes only when they tap Accept (or Edit, which pulls the draft
//  into the page to change it). Notes never change the text.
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

    /// Puts the draft into the script (notes change nothing).
    func accept(_ proposal: Proposal) {
        guard proposal.task.isNote || apply(proposal, forEditing: false) else { return }
        setStatus(.accepted, for: proposal)
    }

    /// Pulls the draft into the page and brings that section into focus,
    /// so the creator can change it there.
    func edit(_ proposal: Proposal) {
        guard !proposal.task.isNote, apply(proposal, forEditing: true) else { return }
        setStatus(.edited, for: proposal)
        editor.focus(on: proposal.task.section)
    }

    func dismiss(_ proposal: Proposal) {
        setStatus(.dismissed, for: proposal)
    }

    /// Returns false (and explains) when it can't be applied safely.
    private func apply(_ proposal: Proposal, forEditing: Bool) -> Bool {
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
                return false
            }
        default:
            updated = Self.appending(draft, to: current)
        }
        editor.draft[keyPath: keyPath] = updated
        return true
    }

    private static func appending(_ addition: String, to text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? addition : "\(trimmed)\n\n\(addition)"
    }

    private func setStatus(_ status: ContributionStatus, for proposal: Proposal) {
        guard let index = proposals.firstIndex(where: { $0.id == proposal.id }) else { return }
        proposals[index].contribution.status = status
        guard proposal.isSaved else { return }
        let contribution = proposals[index].contribution
        // Best effort: the script already reflects the decision, and the
        // room's record catching up later is harmless.
        Task { _ = try? await api.updateContribution(contribution) }
    }
}
