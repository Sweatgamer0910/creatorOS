//
//  ScriptReview.swift
//  CreatorOS
//
//  The rules for reviewing drafts on the script page (prompt 53): the
//  order drafts sit in, which one item carries the page's only amber
//  button, where each draft would go, and when an Accept can still be
//  taken back. Pure, so it's tested without a screen.
//

import Foundation

nonisolated enum ScriptReview {

    /// A Writer proposal, as far as the page's order cares.
    struct WriterDraft: Hashable {
        let id: String
        let section: ScriptSection
        /// Pacing and payoff notes: nothing to apply, so never amber.
        let isNote: Bool
        /// One of the alternate hooks: they share one deck.
        let isHookOption: Bool
    }

    /// A rules rewrite waiting for a decision.
    struct RuleDraft: Hashable {
        let id: UUID
        let section: ScriptSection
    }

    /// Something on the page waiting for Accept.
    enum Pending: Hashable {
        /// The alternate hooks, shown one at a time.
        case hooks
        case writer(String)
        case rule(UUID)
    }

    /// The one thing on the page that gets the amber button.
    enum Amber: Hashable {
        case draft(Pending)
        /// The video's next step at the end of a finished page.
        case nextStep
    }

    /// Drafts in page order: section by section, and in each the hooks
    /// deck first, then the Writer's drafts in the order they arrived,
    /// then rewrites by rules. Notes are left out: "Got It" is never amber.
    static func pending(writer: [WriterDraft], rules: [RuleDraft]) -> [Pending] {
        ScriptSection.allCases.flatMap { section -> [Pending] in
            let mine = writer.filter { $0.section == section && !$0.isNote }
            var items: [Pending] = mine.contains(where: \.isHookOption) ? [.hooks] : []
            items += mine.filter { !$0.isHookOption }.map { .writer($0.id) }
            items += rules.filter { $0.section == section }.map { .rule($0.id) }
            return items
        }
    }

    /// The first draft waiting on the page, else the next step, else
    /// nothing. Everything else gets quiet or secondary actions, so there's
    /// never more than one amber button.
    static func amber(pending: [Pending], hasNextStep: Bool) -> Amber? {
        if let first = pending.first { return .draft(first) }
        return hasNextStep ? .nextStep : nil
    }

    // MARK: Where a draft goes

    /// Said above a draft, so it's clear what Accept will do.
    static func placement(for task: WriterTask) -> String? {
        switch task {
        case .nextBeat(let section): "Adds to the end of the \(section.title.lowercased())"
        case .outline(let section): "Adds an outline to the end of the \(section.title.lowercased())"
        case .alternateHooks: "Replaces your hook"
        case .matchStyle(let section, _): "Replaces the whole \(section.title.lowercased())"
        case .tighten(_, let paragraph): "Replaces \u{201C}\(clip(paragraph))\u{201D}"
        case .fixLine(_, let line, _): "Replaces \u{201C}\(clip(line))\u{201D}"
        case .pacingNote, .payoffNote: nil
        }
    }

    /// The start of a passage, enough to recognize it.
    static func clip(_ text: String, limit: Int = 60) -> String {
        let flat = text.split(whereSeparator: \.isNewline).joined(separator: " ")
        return flat.count <= limit ? flat : String(flat.prefix(limit)).trimmingCharacters(in: .whitespaces) + "…"
    }

    // MARK: Undo

    /// What an Accept changed in one section, so it can be taken back.
    struct Applied: Hashable {
        let section: ScriptSection
        let before: String
        let after: String
    }

    /// The section's text with the Accept taken back, or nil when it's
    /// been changed since (undoing would throw away the creator's typing).
    static func undo(_ applied: Applied, current: String) -> String? {
        current == applied.after ? applied.before : nil
    }
}
