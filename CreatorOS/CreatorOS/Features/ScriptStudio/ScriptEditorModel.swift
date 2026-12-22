//
//  ScriptEditorModel.swift
//  CreatorOS
//
//  One script being edited. Autosaves a moment after typing stops, like
//  the web Script Studio, and tracks which section is in focus. Every
//  save also keeps a version on this iPhone (ScriptVersionStore).
//

import Foundation

@Observable
@MainActor
final class ScriptEditorModel {

    enum SaveState: Equatable {
        case saved
        /// Edited; a save is scheduled.
        case pending
        case saving
        /// Saving is paused until the script has a title.
        case needsTitle
        case failed(String)
    }

    /// How long typing has to pause before an autosave.
    static let autosaveDelay: Duration = .seconds(1)

    /// The script as edited. Call `draftChanged()` after the view mutates it.
    var draft: Script
    private(set) var saveState: SaveState = .saved
    /// The expanded section in focus mode; nil shows every section.
    private(set) var focusedSection: ScriptSection?

    let api: any CreatorAPI
    let versions: ScriptVersionStore
    private let onSaved: (Script) -> Void
    private var saveTask: Task<Void, Never>?

    init(
        script: Script,
        api: any CreatorAPI,
        versions: ScriptVersionStore? = nil,
        onSaved: @escaping (Script) -> Void
    ) {
        self.draft = script
        self.api = api
        self.versions = versions ?? ScriptVersionStore.store(isDeviceOnly: isDeviceOnly(api))
        self.onSaved = onSaved
    }

    // MARK: Version history

    /// Puts an earlier version back. The text as it is now is kept as a
    /// version first, so restoring can itself be undone. Autosave then
    /// saves the restored text like any edit.
    func restore(_ version: ScriptVersion) async {
        await versions.record(draft)
        var restored = version.script
        restored.updatedAt = draft.updatedAt
        draft = restored
    }

    // MARK: Focus mode

    func toggleFocus(on section: ScriptSection) {
        focusedSection = focusedSection == section ? nil : section
    }

    /// Brings one section into focus (the Writer's Edit uses this).
    func focus(on section: ScriptSection) {
        focusedSection = section
    }

    func exitFocus() {
        focusedSection = nil
    }

    // MARK: Autosave

    /// Restarts the autosave countdown. Any save in flight is cancelled and
    /// replaced, so the newest text always wins.
    func draftChanged() {
        saveState = .pending
        saveTask?.cancel()
        saveTask = Task {
            try? await Task.sleep(for: Self.autosaveDelay)
            guard !Task.isCancelled else { return }
            await save()
        }
    }

    /// Saves right away if anything is unsaved (leaving the editor, retry).
    func saveNow() async {
        switch saveState {
        case .pending, .failed, .needsTitle:
            saveTask?.cancel()
            await save()
        case .saved, .saving:
            break
        }
    }

    private func save() async {
        guard !draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            saveState = .needsTitle
            return
        }
        saveState = .saving
        let snapshot = draft
        do {
            let stored = try await api.updateScript(snapshot)
            if stored.id != draft.id {
                // Made offline and synced since: carry on under the
                // server's id, so the next save and the history match.
                await versions.moveVersions(from: draft.id, to: stored.id)
                draft = draft.withID(stored.id)
            }
            onSaved(stored)
            await versions.record(stored)
            // Typing during the save already scheduled the next one.
            if draft == snapshot.withID(stored.id) {
                saveState = .saved
            }
        } catch is CancellationError {
            // Replaced by a newer save.
        } catch {
            saveState = .failed((error as? LocalizedError)?.errorDescription ?? "Couldn't save. Try again.")
            Haptics.error()
        }
    }
}
