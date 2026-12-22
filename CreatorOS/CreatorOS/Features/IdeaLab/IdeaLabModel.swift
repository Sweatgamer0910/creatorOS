//
//  IdeaLabModel.swift
//  CreatorOS
//
//  State and actions for the native Idea Lab. Talks only to CreatorAPI, so
//  it works the same against the mock today and the live API later.
//

import Foundation

@Observable
@MainActor
final class IdeaLabModel {

    enum Phase: Equatable {
        case loading
        case loaded
        case failed(String)
    }

    private(set) var ideas: [Idea] = []
    private(set) var series: [Series] = []
    /// For each idea's Start Script or Open Script, and Add to Pipeline.
    /// Empty if they couldn't load (those menu items then don't show).
    private(set) var scripts: [Script] = []
    private(set) var cards: [ContentItem] = []
    private(set) var rooms: [VideoRoom] = []
    private(set) var hasLoadedLinks = false
    /// A script to open in the editor (just started, or the idea's own).
    var openedScript: OpenedScript?
    private(set) var phase: Phase = .loading
    private(set) var isCapturing = false
    /// The quick-capture field's text.
    var draftTitle = ""
    /// A failed capture or delete, shown as an alert. Set back to nil to dismiss.
    var errorMessage: String?
    /// A refresh that failed while ideas were already showing. Shown inline
    /// above them, with Retry; cleared by the next successful load.
    private(set) var refreshError: String?

    struct OpenedScript: Identifiable, Hashable {
        let script: Script
        /// Just started: the editor puts the cursor in the hook.
        let isNew: Bool
        var id: Script.ID { script.id }
    }

    private let api: any CreatorAPI
    private let engine: any TeamEngine
    private var hasLoaded = false

    init(api: any CreatorAPI, engine: any TeamEngine = MockTeamEngine()) {
        self.api = api
        self.engine = engine
    }

    // MARK: Loading

    /// First appearance only. Switching tabs doesn't refetch; pull to refresh does.
    func loadIfNeeded() async {
        guard !hasLoaded else { return }
        await load()
    }

    func load() async {
        do {
            async let loadedIdeas = api.listIdeas()
            async let loadedSeries = api.listSeries()
            (ideas, series) = try await (loadedIdeas, loadedSeries)
            await loadLinks()
            PerformanceMarks.firstContent()
            phase = .loaded
            hasLoaded = true
            refreshError = nil
        } catch is CancellationError {
            // The pull to refresh or the screen went away; keep what's shown.
        } catch {
            if hasLoaded {
                refreshError = Self.message(for: error)
            } else {
                phase = .failed(Self.message(for: error))
            }
        }
    }

    // MARK: Actions

    /// Saves the quick-capture text as a new idea. Returns true on success
    /// so the view can keep the field focused for the next one.
    @discardableResult
    func capture() async -> Bool {
        let title = draftTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, !isCapturing else { return false }
        isCapturing = true
        defer { isCapturing = false }

        do {
            let idea = try await api.createIdea(NewIdea(title: title))
            ideas.insert(idea, at: 0)
            // Every saved idea gets its video room, and the Researcher
            // starts on a brief in the background.
            Task { [api, engine] in
                await TeamDesk.shared.openRoom(for: idea, api: api, engine: engine)
            }
            // Only clear what was saved, not anything typed while it saved.
            if draftTitle.trimmingCharacters(in: .whitespacesAndNewlines) == title {
                draftTitle = ""
            }
            Haptics.success()
            return true
        } catch {
            report(error)
            return false
        }
    }

    // MARK: Scripts and cards

    private func loadLinks() async {
        guard let loadedScripts = try? await api.listScripts(),
              let loadedCards = try? await api.listPipeline() else { return }
        scripts = loadedScripts
        cards = loadedCards
        rooms = (try? await api.listRooms()) ?? []
        hasLoadedLinks = true
    }

    func script(for idea: Idea) -> Script? {
        scripts.first { $0.ideaId == idea.id }
    }

    /// Only once links have loaded, so a failed load never offers a
    /// second card.
    func needsCard(_ idea: Idea) -> Bool {
        hasLoadedLinks && TeamDesk.existingCard(forIdea: idea.id, in: cards, rooms: rooms) == nil
    }

    /// Starts the idea's script (linked to its card and room) and opens it.
    func startScript(for idea: Idea) async {
        do {
            let script = try await TeamDesk.shared.startScript(for: idea, api: api)
            await loadLinks()
            Haptics.success()
            openedScript = OpenedScript(script: script, isNew: !script.hasWriting)
        } catch {
            report(error)
        }
    }

    func openScript(for idea: Idea) {
        guard let script = script(for: idea) else { return }
        openedScript = OpenedScript(script: script, isNew: false)
    }

    /// For ideas saved before every idea got a card.
    func addToPipeline(_ idea: Idea) async {
        do {
            try await TeamDesk.shared.addToPipeline(idea, api: api)
            await loadLinks()
            Haptics.success()
        } catch {
            report(error)
        }
    }

    /// Saves an edited idea. Throws so the editor sheet can show the error
    /// itself (an alert here couldn't appear over the sheet).
    func save(_ idea: Idea) async throws {
        do {
            let stored = try await api.updateIdea(idea)
            if let index = ideas.firstIndex(where: { $0.id == stored.id }) {
                ideas[index] = stored
            }
            Haptics.success()
        } catch {
            Haptics.error()
            throw error
        }
    }

    /// Removes the idea right away and puts it back if the server refuses.
    func delete(_ idea: Idea) async {
        guard let index = ideas.firstIndex(where: { $0.id == idea.id }) else { return }
        ideas.remove(at: index)
        do {
            try await api.deleteIdea(id: idea.id)
        } catch {
            ideas.insert(idea, at: min(index, ideas.count))
            report(error)
        }
    }

    // MARK: Series

    /// "30-Day Challenges · Ep 3", or nil when the idea isn't in a series.
    func seriesLabel(for idea: Idea) -> String? {
        guard let seriesId = idea.seriesId,
              let title = series.first(where: { $0.id == seriesId })?.title
        else { return nil }
        guard let episode = idea.episodeNumber else { return title }
        return "\(title) · Ep \(episode)"
    }

    /// The episode number after the highest one already used in a series,
    /// ignoring the idea being edited.
    func nextEpisode(in seriesId: Series.ID, excluding ideaId: Idea.ID) -> Int {
        let used = ideas
            .filter { $0.seriesId == seriesId && $0.id != ideaId }
            .compactMap(\.episodeNumber)
        return (used.max() ?? 0) + 1
    }

    // MARK: Errors

    private func report(_ error: Error) {
        guard !(error is CancellationError) else { return }
        errorMessage = Self.message(for: error)
        Haptics.error()
    }

    static func message(for error: Error) -> String {
        (error as? LocalizedError)?.errorDescription ?? "Something went wrong. Try again."
    }
}
