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
    private(set) var phase: Phase = .loading
    /// A refresh that failed while scripts were already showing.
    var errorMessage: String?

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
            phase = .loaded
            hasLoaded = true
        } catch is CancellationError {
            // Pull to refresh or the screen went away; keep what's shown.
        } catch {
            let message = (error as? LocalizedError)?.errorDescription ?? "Something went wrong. Try again."
            if hasLoaded {
                errorMessage = message
            } else {
                phase = .failed(message)
            }
        }
    }

    func script(id: Script.ID) -> Script? {
        scripts.first { $0.id == id }
    }

    /// Called by the editor after each successful save.
    func didSave(_ script: Script) {
        if let index = scripts.firstIndex(where: { $0.id == script.id }) {
            scripts[index] = script
        }
    }
}
