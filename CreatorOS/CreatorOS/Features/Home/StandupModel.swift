//
//  StandupModel.swift
//  CreatorOS
//
//  The Producer's standup at the top of Home. Code gathers the pipeline,
//  rooms and team work and builds the rows (ProducerStandup); when the
//  engine is ready, the Producer words them. Without it, the same rows show
//  in code's own words.
//
//  On a break (BreakMode), what's due and what's stuck wait: only what the
//  team drafted is listed, since that's news rather than a nudge.
//

import Foundation

@Observable
@MainActor
final class StandupModel {

    enum Phase: Equatable {
        case loading
        case loaded
        case failed(String)
    }

    /// When Home was last opened, so "drafted since your last visit" means
    /// something. Stored on this iPhone only.
    static let lastVisitKey = "producerLastVisit"

    private(set) var phase: Phase = .loading
    private(set) var rows: [StandupRow] = []
    /// The Producer's checked wording for the current rows.
    private(set) var phrasing: StandupPhrasing?
    /// The opening as it streams in; nil when the Producer isn't writing.
    private(set) var streamingOpening: String?
    /// The drafts cutoff for this session.
    let since: Date
    /// True while the creator is on a break: due and stuck rows are held.
    private(set) var isOnBreak = false

    private let api: any CreatorAPI
    private let engine: any TeamEngine
    private var phrasedRows: [StandupRow] = []
    private var phrasingTask: Task<Void, Never>?

    init(api: any CreatorAPI, engine: any TeamEngine, defaults: UserDefaults = .standard, now: Date = .now) {
        self.api = api
        self.engine = engine
        // First visit: count what the team drafted in the last day.
        since = defaults.object(forKey: Self.lastVisitKey) as? Date
            ?? Calendar.current.date(byAdding: .day, value: -1, to: now) ?? now
        defaults.set(now, forKey: Self.lastVisitKey)
    }

    var availability: TeamAvailability { engine.availability }
    var usesSampleAnswers: Bool { engine.usesSampleAnswers }
    var isPhrasing: Bool { streamingOpening != nil }

    func rows(in section: StandupRow.Section) -> [StandupRow] {
        rows.filter { $0.section == section }
    }

    /// The Producer's line for a row, when it wrote one that checks out.
    func line(for row: StandupRow) -> String? {
        phrasing?.lines[row.id]
    }

    // MARK: Loading

    func load() async {
        do {
            // The pipeline is required; rooms and team work add to it when
            // the API has them (the live API doesn't serve rooms yet).
            async let loadedPipeline = api.listPipeline()
            async let loadedRooms = try? api.listRooms()
            async let loadedIdeas = try? api.listIdeas()
            let pipeline = try await loadedPipeline
            let rooms = await loadedRooms ?? []
            let ideas = await loadedIdeas ?? []

            var contributions: [VideoRoom.ID: [Contribution]] = [:]
            var handoffs: [VideoRoom.ID: [Handoff]] = [:]
            for room in rooms where room.stage != .published {
                contributions[room.id] = try? await api.listContributions(roomID: room.id)
                handoffs[room.id] = try? await api.listHandoffs(roomID: room.id)
            }

            isOnBreak = BreakMode.shared.isOnBreak
            rows = Self.visibleRows(ProducerStandup.rows(
                pipeline: pipeline, rooms: rooms, ideas: ideas,
                contributions: contributions, handoffs: handoffs, since: since
            ), isOnBreak: isOnBreak)
            phase = .loaded
            phraseIfNeeded()
        } catch is CancellationError {
            // The screen went away; keep what's shown.
        } catch {
            if phase != .loaded {
                phase = .failed(ChannelMemoryModel.message(for: error))
            }
        }
    }

    /// On a break, only the drafted rows: nothing due, nothing stuck.
    nonisolated static func visibleRows(_ rows: [StandupRow], isOnBreak: Bool) -> [StandupRow] {
        isOnBreak ? rows.filter { $0.section == .drafted } : rows
    }

    // MARK: Phrasing

    /// Asks the Producer to word the rows, once per set of rows. Anything
    /// that goes wrong leaves code's words in place: phrasing is optional.
    private func phraseIfNeeded() {
        guard rows != phrasedRows else { return }
        phrasingTask?.cancel()
        phrasing = nil
        streamingOpening = nil
        phrasedRows = rows
        guard engine.availability.isReady, !rows.isEmpty else { return }

        let request = StandupRequest(rows: rows)
        let engine = engine
        phrasingTask = Task {
            streamingOpening = ""
            defer { streamingOpening = nil }
            do {
                for try await event in engine.phraseStandup(request) {
                    switch event {
                    case .partial(let opening):
                        streamingOpening = opening
                    case .completed(let result):
                        phrasing = result
                    }
                }
            } catch {
                // Phrasing failed or was cancelled: the rows still stand.
            }
        }
    }
}
