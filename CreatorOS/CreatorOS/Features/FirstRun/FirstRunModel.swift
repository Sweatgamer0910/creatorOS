//
//  FirstRunModel.swift
//  CreatorOS
//
//  Page one's work: saving "What's your next video about?" as a real idea
//  (through the same API as Idea Lab, so it's in the store at once) and
//  pinning it as Home's hero.
//

import Foundation

@Observable
@MainActor
final class FirstRunModel {

    var title = ""
    /// The idea once it's saved. Going back shows it instead of the field.
    private(set) var saved: Idea?
    private(set) var isSaving = false
    /// Why the save failed, shown under the field.
    private(set) var errorMessage: String?

    private let pins: FirstRun.PinStore

    init(pins: FirstRun.PinStore = FirstRun.PinStore()) {
        self.pins = pins
    }

    var canSave: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !isSaving && saved == nil
    }

    /// Saves the idea and pins it as Home's hero. Returns it, or nil when
    /// nothing was saved (the reason is in `errorMessage`).
    func save(using api: any CreatorAPI, now: Date = .now) async -> Idea? {
        guard canSave else { return nil }
        isSaving = true
        errorMessage = nil
        defer { isSaving = false }
        do {
            let idea = try await api.createIdea(NewIdea(title: title.trimmingCharacters(in: .whitespacesAndNewlines)))
            saved = idea
            pins.pin = FirstRun.HeroPin(ideaID: idea.id, pinnedAt: now)
            return idea
        } catch {
            errorMessage = ChannelMemoryModel.message(for: error)
            return nil
        }
    }

    /// Typing again clears an old error.
    func titleChanged() {
        errorMessage = nil
    }
}
