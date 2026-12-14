//
//  ScriptStudioModel.swift
//  CreatorOS
//
//  The script list. The editor reports each autosave back here so the list
//  stays current without refetching.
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
    private(set) var phase: Phase = .loading
    /// A refresh that failed while content was already showing. Shown
    /// inline above it, with Retry; cleared by the next successful load.
    private(set) var refreshError: String?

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
            scripts = try await api.listScripts()
            rooms = (try? await api.listRooms()) ?? []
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

    func script(id: Script.ID) -> Script? {
        scripts.first { $0.id == id }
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
