//
//  CreatorOSShortcuts.swift
//  CreatorOS
//
//  App Shortcuts: ready to use from Siri, Spotlight and the Shortcuts app
//  with no setup. Phrases are a public contract once shipped (people learn
//  them), so add new ones rather than renaming these.
//
//  App Shortcut phrases can't include free text, so the phrase starts the
//  intent and Siri then asks "What's the video idea?".
//

import AppIntents

nonisolated struct CreatorOSShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: AddVideoIdeaIntent(),
            phrases: [
                "Add a video idea to \(.applicationName)",
                "Save a video idea in \(.applicationName)",
                "New \(.applicationName) idea",
            ],
            shortTitle: "Add Video Idea",
            systemImageName: "lightbulb"
        )
    }
}
