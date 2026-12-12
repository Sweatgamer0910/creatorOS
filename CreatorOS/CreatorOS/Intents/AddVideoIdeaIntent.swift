//
//  AddVideoIdeaIntent.swift
//  CreatorOS
//
//  "Add a video idea to CreatorOS" from Siri, Spotlight, Shortcuts and the
//  Action button. Saves the idea the same way the share extension does:
//  into the idea inbox, which the app then imports through CreatorAPI.
//
//  Runs inside the app's process, often on a cold launch with no UI, so
//  the session comes from AppDependencyManager (registered in
//  CreatorOSApp.init) rather than the SwiftUI environment.
//

import AppIntents

struct AddVideoIdeaIntent: AppIntent {
    static let title: LocalizedStringResource = "Add a Video Idea"
    static let description = IntentDescription(
        "Saves a video idea to your CreatorOS Idea Lab.",
        categoryName: "Ideas"
    )

    @Parameter(title: "Idea", requestValueDialog: "What's the video idea?")
    var idea: String

    @Dependency private var session: AuthSession

    static var parameterSummary: some ParameterSummary {
        Summary("Add \(\.$idea) to Idea Lab")
    }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let title = idea.trimmingCharacters(in: .whitespacesAndNewlines)
        // Ask again before saving anything: a needs-value error re-runs
        // perform() from the top, so the save has to come after it.
        guard !title.isEmpty else {
            throw $idea.needsValueError("What's the video idea?")
        }
        // Read now, not at launch: the user may have signed in or out since.
        let api = await session.api
        try await IdeaCapture.save(title: title, using: api)
        return .result(dialog: "Added “\(title)” to your Idea Lab.")
    }
}

/// The one way a quick idea gets saved outside Idea Lab.
@MainActor
enum IdeaCapture {
    /// Queues the idea like the share extension does, then imports it right
    /// away since the app is already running. Builds without the App Group
    /// (device builds for now, see AppGroup.swift) save it directly.
    static func save(title: String, using api: any CreatorAPI) async throws {
        do {
            if IdeaInbox.isAvailable {
                try IdeaInbox.enqueue(QueuedIdea(title: title))
                // If this import fails, the idea stays queued and the next
                // import (when the app becomes active) picks it up.
                await IdeaImporter.shared.importPending(using: api)
            } else {
                let idea = try await api.createIdea(NewIdea(title: title))
                IdeaImporter.shared.noteSavedElsewhere()
                await TeamDesk.shared.openRoom(for: idea, api: api, engine: TeamEngines.make(api: api))
            }
        } catch {
            throw AddIdeaError.couldNotSave
        }
    }
}

/// Failures Siri and Shortcuts can read out, rather than a generic error.
nonisolated enum AddIdeaError: Error, CustomLocalizedStringResourceConvertible {
    case couldNotSave

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .couldNotSave: "CreatorOS couldn't save that idea. Try again in a moment."
        }
    }
}
