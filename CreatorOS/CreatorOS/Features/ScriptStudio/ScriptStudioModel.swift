//
//  ScriptStudioModel.swift
//  CreatorOS
//
//  The script list. The editor reports each autosave back here so the list
//  stays current without refetching. The + button starts a script from an
//  idea (linked to its card and room) or a blank one.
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

    private(set) var scripts: [Script] = []
    /// For "Open Room". Empty when the API doesn't serve rooms yet.
    private(set) var rooms: [VideoRoom] = []
    /// For "From an Idea". Empty if they couldn't load.
    private(set) var ideas: [Idea] = []
    private(set) var phase: Phase = .loading
    /// A script that was just started, for the editor to open.
    var started: Script?
    private(set) var isStarting = false
    /// Why starting a script failed. Set back to nil to dismiss.
    var errorMessage: String?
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
            scripts = try await api.listScripts()
            rooms = (try? await api.listRooms()) ?? []
            ideas = (try? await api.listIdeas()) ?? []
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
}
