//
//  ScriptToolsModel.swift
//  CreatorOS
//
//  The editor's script tools that work without AI: flagged generic lines,
//  rule-based tightening, the style comparison, and the past scripts "match
//  my style" learns from. Like the Writer's, every rewrite here is a
//  proposal; the creator's text changes only on Accept.
//

import Foundation

@Observable
@MainActor
final class ScriptToolsModel {

    /// A rewrite made by rules, waiting for the creator.
    struct RuleProposal: Identifiable, Hashable {
        let id = UUID()
        let section: ScriptSection
        /// The exact text it replaces.
        let original: String
        let result: RuleTightener.Result
    }

    /// The text selected in a section, for "Tighten this".
    struct Selection: Equatable {
        let section: ScriptSection
        let text: String
    }

    enum StyleState: Equatable {
        case loading
        /// Fewer past scripts with enough words than the examples need.
        case needsMoreScripts(have: Int)
        case ready
    }

    var showsFlags = false
    var selection: Selection?
    private(set) var ruleProposals: [RuleProposal] = []
    /// Why a rules tool did nothing, or couldn't apply.
    var message: String?

    private(set) var styleState: StyleState = .loading
    /// Past scripts with enough words, newest first.
    private(set) var pastScripts: [Script] = []

    private let editor: ScriptEditorModel

    init(editor: ScriptEditorModel) {
        self.editor = editor
    }

    // MARK: Generic lines

    func flags(in section: ScriptSection) -> [LineFlag] {
        guard showsFlags else { return [] }
        return GenericLines.flags(in: editor.draft[keyPath: section.text], section: section)
    }

    /// The rules' own fix for a filler opener: drop it.
    func removeOpener(_ flag: LineFlag) {
        guard flag.rule == .fillerOpener else { return }
        let words = flag.line.split(separator: " ", omittingEmptySubsequences: true)
        let openerWords = flag.match.split(separator: " ").count
        var rest = words.dropFirst(openerWords).joined(separator: " ")
        rest = rest.trimmingCharacters(in: CharacterSet(charactersIn: ", "))
        guard !rest.isEmpty else { return }
        let fixed = rest.prefix(1).uppercased() + rest.dropFirst()
        propose(RuleProposal(
            section: flag.section,
            original: flag.line,
            result: RuleTightener.Result(text: fixed, changes: ["Cut the opener \u{201C}\(flag.match)\u{201D}"])
        ))
    }

    // MARK: Rule tightening

    /// The selection in this section, if its text is still there.
    func selection(in section: ScriptSection) -> Selection? {
        guard let selection, selection.section == section,
              editor.draft[keyPath: section.text].contains(selection.text) else { return nil }
        return selection
    }

    func tightenWithRules(_ selection: Selection) {
        let result = RuleTightener.tighten(selection.text)
        guard result.didChange else {
            message = "The rules found no filler words or wordy phrases to cut there."
            return
        }
        propose(RuleProposal(section: selection.section, original: selection.text, result: result))
        self.selection = nil
    }

    func ruleProposals(for section: ScriptSection) -> [RuleProposal] {
        ruleProposals.filter { $0.section == section }
    }

    /// The last Accept or Dismiss, which Undo can take back for a few
    /// seconds.
    struct Decision: Equatable {
        let proposal: RuleProposal
        let index: Int
        let applied: ScriptReview.Applied?
    }

    private(set) var recent: Decision?
    /// How long Undo stays. Tests shorten it.
    var undoWindow: Duration = Theme.Motion.undoWindow
    private var expiry: Task<Void, Never>?

    var reviewDrafts: [ScriptReview.RuleDraft] {
        ruleProposals.map { ScriptReview.RuleDraft(id: $0.id, section: $0.section) }
    }

    func accept(_ proposal: RuleProposal) {
        let keyPath = proposal.section.text
        let current = editor.draft[keyPath: keyPath]
        guard let range = current.range(of: proposal.original) else {
            message = "That text changed since, so the rewrite can't be swapped in safely."
            Haptics.error()
            return
        }
        let updated = current.replacingCharacters(in: range, with: proposal.result.text)
        editor.draft[keyPath: keyPath] = updated
        decide(proposal, applied: .init(section: proposal.section, before: current, after: updated))
        Haptics.success()
    }

    func dismiss(_ proposal: RuleProposal) {
        decide(proposal, applied: nil)
    }

    /// Puts the proposal back, and takes an accepted rewrite back out of
    /// the page if it hasn't been changed since.
    func undo() {
        guard let decision = recent else { return }
        if let applied = decision.applied {
            let keyPath = applied.section.text
            guard let restored = ScriptReview.undo(applied, current: editor.draft[keyPath: keyPath]) else {
                message = "You've changed that text since, so Undo can't take the rewrite back out without losing your edits. Use the keyboard's Undo instead."
                Haptics.error()
                return
            }
            editor.draft[keyPath: keyPath] = restored
        }
        expiry?.cancel()
        recent = nil
        ruleProposals.insert(decision.proposal, at: min(decision.index, ruleProposals.count))
        Haptics.selection()
    }

    private func decide(_ proposal: RuleProposal, applied: ScriptReview.Applied?) {
        guard let index = ruleProposals.firstIndex(where: { $0.id == proposal.id }) else { return }
        ruleProposals.remove(at: index)
        let decision = Decision(proposal: proposal, index: index, applied: applied)
        recent = decision
        expiry?.cancel()
        expiry = Task { [undoWindow] in
            try? await Task.sleep(for: undoWindow)
            guard !Task.isCancelled, recent == decision else { return }
            recent = nil
        }
    }

    private func propose(_ proposal: RuleProposal) {
        ruleProposals.removeAll { $0.section == proposal.section && $0.original == proposal.original }
        ruleProposals.append(proposal)
    }

    // MARK: Match my style

    func loadPastScripts() async {
        let scripts = (try? await editor.api.listScripts()) ?? []
        pastScripts = StyleExamples.pastScripts(from: scripts, excluding: editor.draft.id)
        styleState = pastScripts.count >= StyleExamples.count ? .ready : .needsMoreScripts(have: pastScripts.count)
    }

    /// How the creator usually writes, across all their past scripts.
    var usualStyle: StyleProfile? { StyleProfile(scripts: pastScripts) }

    /// The scripts whose excerpts the Writer gets as examples.
    var exampleScripts: [Script] { Array(pastScripts.prefix(StyleExamples.count)) }

    var examples: [String] {
        exampleScripts.map { StyleExamples.excerpt(of: $0, limit: StyleExamples.characterLimits[0]) }
    }

    func style(of section: ScriptSection) -> StyleProfile? {
        StyleProfile(text: editor.draft[keyPath: section.text])
    }
}
