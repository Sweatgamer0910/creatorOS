//
//  ScriptStudioModel.swift
//  CreatorOS
//
//  The script library. The editor reports each autosave back here so the
//  list stays current without refetching. The + button starts a script
//  from an idea (linked to its card and room) or a blank one. Rows can be
//  duplicated or deleted; a deleted script's room and card stay.
//

import Foundation

@Observable
@MainActor
final class ScriptStudioModel {

    enum Phase: Equatable {
        case loading
        case loaded
        case failed(String)
    }

    private(set) var scripts: [Script] = [] {
        didSet { rebuildLibrary() }
    }
    /// For "Open Room". Empty when the API doesn't serve rooms yet.
    private(set) var rooms: [VideoRoom] = []
    /// For each script's stage, group and due date. Empty if they couldn't load.
    private(set) var cards: [ContentItem] = []
    /// Grouped, sortable and searchable; rebuilt when anything changes.
    private(set) var library = ScriptLibrary(scripts: [], cards: [], rooms: [])
    /// A duplicate or delete in flight, so it can't be started twice.
    private(set) var workingOn: Script.ID?
    /// For "From an Idea". Empty if they couldn't load.
    private(set) var ideas: [Idea] = []
    private(set) var phase: Phase = .loading
    /// A script that was just started, for the editor to open.
    var started: Script?
    private(set) var isStarting = false
    /// Why starting a script failed. Set back to nil to dismiss.
    var errorMessage: String?
    /// The alert's title for `errorMessage`.
    private(set) var errorTitle = "Couldn't start the script"
    /// A refresh that failed while content was already showing. Shown
    /// inline above it, with Retry; cleared by the next successful load.
    private(set) var refreshError: String?

    private let api: any CreatorAPI
    private let desk: TeamDesk
    private var hasLoaded = false

    /// `desk` defaults to the shared one (resolved here, off the default
    /// argument, since it's main-actor isolated).
    init(api: any CreatorAPI, desk: TeamDesk? = nil) {
        self.api = api
        self.desk = desk ?? .shared
    }

    func loadIfNeeded() async {
        guard !hasLoaded else { return }
        await load()
    }

    func load() async {
        do {
            let scripts = try await api.listScripts()
            rooms = (try? await api.listRooms()) ?? []
            cards = (try? await api.listPipeline()) ?? []
            ideas = (try? await api.listIdeas()) ?? []
            // Last, so the library is built once with everything.
            self.scripts = scripts
            PerformanceMarks.firstContent()
            phase = .loaded
            hasLoaded = true
            refreshError = nil
        } catch is CancellationError {
            // Pull to refresh or the screen went away; keep what's shown.
        } catch {
            let message = (error as? LocalizedError)?.errorDescription ?? "Something went wrong. Try again."
            if hasLoaded {
                refreshError = message
            } else {
                phase = .failed(message)
            }
        }
    }

    /// Follows a script made offline to its server id.
    func script(id: Script.ID) -> Script? {
        let resolved = resolvedID(id, in: api)
        return scripts.first { $0.id == resolved || $0.id == id }
    }

    // MARK: Starting a script

    /// Ideas that don't have a script yet, newest first.
    var ideasWithoutScript: [Idea] {
        let scripted = Set(scripts.compactMap(\.ideaId))
        return ideas.filter { !scripted.contains($0.id) }
    }

    func startScript(for idea: Idea) async {
        await start { try await self.desk.startScript(for: idea, api: self.api) }
    }

    func startBlankScript() async {
        await start { try await self.desk.startBlankScript(api: self.api) }
    }

    private func start(_ make: () async throws -> Script) async {
        guard !isStarting else { return }
        isStarting = true
        defer { isStarting = false }
        do {
            let script = try await make()
            await load()
            Haptics.success()
            started = script
        } catch {
            errorTitle = "Couldn't start the script"
            errorMessage = (error as? LocalizedError)?.errorDescription ?? "The script couldn't be started. Try again."
            Haptics.error()
        }
    }

    /// The room this script belongs to: linked directly, or through its idea.
    func room(for script: Script) -> VideoRoom? {
        rooms.first { $0.scriptID == script.id }
            ?? script.ideaId.flatMap { ideaID in rooms.first { $0.ideaID == ideaID } }
    }

    /// Called by the editor after each successful save.
    func didSave(_ script: Script) {
        if let index = scripts.firstIndex(where: { $0.id == script.id }) {
            scripts[index] = script
        }
    }

    private func rebuildLibrary() {
        library = ScriptLibrary(scripts: scripts, cards: cards, rooms: rooms)
    }

    // MARK: Duplicate and delete

    /// "Title (Copy)": a new script, then its text and completion saved
    /// into it. Not linked to the idea, so it doesn't claim that video.
    func duplicate(_ script: Script) async {
        guard workingOn == nil else { return }
        workingOn = script.id
        defer { workingOn = nil }
        do {
            let copy = try await api.createScript(title: ScriptStudioModel.copyTitle(script.title), ideaID: nil)
            var filled = script.withID(copy.id)
            filled.title = copy.title
            filled.ideaId = nil
            do {
                _ = try await api.updateScript(filled)
            } catch {
                errorTitle = "Couldn't copy the text"
                errorMessage = "The copy was made, but its text didn't save. Open it and paste the text, or delete it."
                Haptics.error()
                await load()
                return
            }
            await load()
            Haptics.success()
        } catch {
            errorTitle = "Couldn't duplicate the script"
            errorMessage = (error as? LocalizedError)?.errorDescription ?? "The script couldn't be copied. Try again."
            Haptics.error()
        }
    }

    nonisolated static func copyTitle(_ title: String) -> String {
        "\(title.trimmingCharacters(in: .whitespacesAndNewlines)) (Copy)"
    }

    /// Removes it right away and puts it back if the delete is refused.
    /// Its room and card stay, without the link.
    func delete(_ script: Script) async {
        guard workingOn == nil, let index = scripts.firstIndex(where: { $0.id == script.id }) else { return }
        workingOn = script.id
        defer { workingOn = nil }
        scripts.remove(at: index)
        do {
            try await api.deleteScript(id: script.id)
            Haptics.success()
            await load()
        } catch CreatorAPIError.notFound {
            // Already gone.
        } catch {
            scripts.insert(script, at: min(index, scripts.count))
            errorTitle = "Couldn't delete the script"
            errorMessage = (error as? LocalizedError)?.errorDescription ?? "The script couldn't be deleted. Try again."
            Haptics.error()
        }
    }
}
