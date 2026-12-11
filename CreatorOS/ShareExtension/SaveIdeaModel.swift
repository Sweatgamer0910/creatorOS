//
//  SaveIdeaModel.swift
//  ShareExtension
//
//  State for the "Save to CreatorOS" sheet: read what was shared, suggest
//  a title, let the user edit it, and queue the idea for the app.
//

import Foundation

@Observable
@MainActor
final class SaveIdeaModel {
    enum Phase: Equatable {
        case reading
        case ready
        case saving
        case saved
        /// This build can't hand ideas to the app (no App Group on device
        /// builds until the paid developer program; see IdeaInbox.swift).
        case unavailable
    }

    private(set) var phase: Phase
    private(set) var content = SharedContent()
    private(set) var isFetchingTitle = false
    var title = "" {
        didSet { if phase == .ready { hasEditedTitle = true } }
    }
    var errorMessage: String?
    private var hasEditedTitle = false

    private let isInboxAvailable: Bool

    init(isInboxAvailable: Bool = IdeaInbox.isAvailable) {
        self.isInboxAvailable = isInboxAvailable
        self.phase = isInboxAvailable ? .reading : .unavailable
    }

    var canSave: Bool {
        phase == .ready && !trimmedTitle.isEmpty
    }

    private var trimmedTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func load(from items: [NSExtensionItem]) async {
        guard phase == .reading else { return }
        show(await SharedContent.read(from: items))
    }

    /// Fills the sheet from shared content, then looks up the link's title
    /// unless the shared text already gave one or the user starts typing.
    func show(_ content: SharedContent) {
        self.content = content
        title = content.suggestedTitle
        phase = .ready
        hasEditedTitle = false
        guard let link = content.link, content.suggestedTitle.isEmpty else { return }
        isFetchingTitle = true
        Task {
            let fetched = await SharedContent.fetchTitle(for: link)
            isFetchingTitle = false
            if let fetched, !fetched.isEmpty, !hasEditedTitle {
                title = fetched
                hasEditedTitle = false
            }
        }
    }

    /// Queues the idea for the app. Returns true once it's safely written.
    func save() -> Bool {
        guard canSave else { return false }
        phase = .saving
        // Shared text that isn't the title is kept as the idea's notes.
        let extra = content.textWithoutLink.flatMap { $0 == trimmedTitle ? nil : $0 }
        do {
            try IdeaInbox.enqueue(QueuedIdea(title: trimmedTitle, link: content.link, notes: extra))
            phase = .saved
            return true
        } catch {
            errorMessage = error.localizedDescription
            phase = .ready
            return false
        }
    }
}
