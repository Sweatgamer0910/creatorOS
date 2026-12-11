//
//  IdeaImporter.swift
//  CreatorOS
//
//  Imports ideas shared through "Save to CreatorOS" (see IdeaInbox.swift)
//  into the user's ideas through CreatorAPI. Runs whenever the app becomes
//  active, which includes launch.
//

import Foundation

@Observable
@MainActor
final class IdeaImporter {

    static let shared = IdeaImporter()

    /// Goes up after each import that saved something, so Idea Lab can
    /// reload and show the new ideas.
    private(set) var importCount = 0
    private var isImporting = false

    /// For ideas saved straight through the API (Siri on builds without the
    /// App Group), so Idea Lab still reloads.
    func noteSavedElsewhere() {
        importCount += 1
    }

    /// Saves each queued idea, removing it from the inbox only once it's
    /// saved; anything that fails stays queued for next time.
    func importPending(using api: any CreatorAPI) async {
        guard !isImporting else { return }
        isImporting = true
        defer { isImporting = false }

        var saved = 0
        for (file, queued) in IdeaInbox.pending() {
            do {
                _ = try await api.createIdea(NewIdea(title: queued.title, notes: queued.ideaNotes))
                IdeaInbox.remove(file)
                saved += 1
            } catch {
                // Offline, cancelled, or rejected: keep it for the next try.
                continue
            }
        }
        if saved > 0 {
            importCount += 1
        }
    }
}
