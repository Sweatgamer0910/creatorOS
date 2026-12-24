//
//  ScriptPage.swift
//  CreatorOS
//
//  The rules behind the script page, kept out of the view so they're
//  tested: the text style the creator picked, when the save status is
//  worth showing, when the page steps back while they type, and the one
//  next step at the end of a finished script.
//

import Foundation

nonisolated enum ScriptPage {

    // MARK: Text style

    /// How the creator's words are set on the page. Remembered.
    enum TextStyle: String, CaseIterable, Identifiable, Sendable {
        case serif, sans

        static let storageKey = "scriptEditor.textStyle"

        var id: Self { self }
        var label: String {
            switch self {
            case .serif: "Serif"
            case .sans: "Sans"
            }
        }
    }

    // MARK: Save status

    /// What the page says about saving. Nothing at all most of the time:
    /// only a problem, or a save that just finished when the creator isn't
    /// mid-sentence.
    enum SaveNotice: Equatable, Sendable {
        case saved
        case needsTitle
        case failed(String)

        var isProblem: Bool { self != .saved }
    }

    /// The notice after the save state changes.
    ///
    /// - A problem shows as soon as it happens and stays through the
    ///   retries (pending, saving), so it never flickers.
    /// - Pending and saving show nothing otherwise: autosave is quiet.
    /// - A finished save shows "Saved" when it fixes a problem, or when
    ///   the creator isn't typing (an accepted proposal, a restored
    ///   version, a section marked complete). While typing, it stays quiet.
    static func notice(
        after state: ScriptEditorModel.SaveState,
        showing current: SaveNotice?,
        isTyping: Bool
    ) -> SaveNotice? {
        switch state {
        case .needsTitle:
            return .needsTitle
        case .failed(let message):
            return .failed(message)
        case .pending, .saving:
            return current?.isProblem == true ? current : nil
        case .saved:
            if current?.isProblem == true { return .saved }
            return isTyping ? nil : .saved
        }
    }

    // MARK: Stepping back while typing

    /// Whether everything but the text steps back. It does from the first
    /// keystroke after a field gets the cursor, and comes back when the
    /// keyboard goes away, text is selected (Tighten needs its bar), or a
    /// tool is opened.
    struct Quiet: Equatable, Sendable {
        private(set) var isQuiet = false

        enum Event: Sendable {
            case typed, selected, toolOpened, keyboardDismissed
        }

        mutating func handle(_ event: Event) {
            switch event {
            case .typed: isQuiet = true
            case .selected, .toolOpened, .keyboardDismissed: isQuiet = false
            }
        }
    }

    // MARK: Next step

    /// The video this script belongs to, from the same records Home uses.
    /// Nil when the script isn't linked to a card, room or idea.
    static func video(
        for script: Script,
        pipeline: [ContentItem],
        rooms: [VideoRoom],
        ideas: [Idea]
    ) -> NextStep.Video? {
        NextStep.videos(pipeline: pipeline, rooms: rooms, scripts: [script], ideas: ideas)
            .first { $0.script?.id == script.id }
    }

    /// The one step at the end of the page: only once every written
    /// section is complete, and only a step past writing (Plan the Shots,
    /// Start Filming, Move to Editing, Mark as Published).
    static func nextStep(for script: Script, video: NextStep.Video?, takeCount: Int) -> NextStep? {
        guard ScriptLibrary.isReady(script), let video,
              let step = NextStep.step(for: video, takeCount: takeCount) else { return nil }
        switch step {
        case .startScript, .finish: return nil
        case .planShots, .startFilming, .moveToEditing, .markPublished: return step
        }
    }
}
