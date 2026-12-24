//
//  InlineDrafts.swift
//  CreatorOS
//
//  What waits under a section's text: the Writer's draft as it streams,
//  its drafts at the place they'd go (SF Pro with the Writer's tint line,
//  so they're clearly not the creator's yet), the alternate hooks as one
//  deck, notes in the margin with "Got It", rewrites by rules, and a few
//  seconds of Undo after each decision. Accept turns a draft into the
//  creator's text, in their own style. Only the page's first waiting
//  draft has an amber button (ScriptReview.amber).
//

import SwiftUI

struct SectionDrafts: View {
    let section: ScriptSection
    let writer: WriterModel
    let tools: ScriptToolsModel
    let amber: ScriptReview.Amber?

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.lg) {
            if let inFlight = writer.inFlight(for: section) {
                StreamingDraft(inFlight: inFlight)
                    .transition(.opacity)
            }
            if section == .hook, !writer.hookOptions.isEmpty {
                HooksDeck(writer: writer, isAmber: amber == .draft(.hooks))
                    .transition(.opacity)
            }
            ForEach(writer.pending(for: section).filter { $0.task != .alternateHooks }) { proposal in
                Group {
                    if proposal.task.isNote {
                        MarginNote(proposal: proposal, isSample: writer.usesSampleAnswers) {
                            writer.accept(proposal)
                        }
                    } else {
                        InlineDraft(
                            proposal: proposal, isSample: writer.usesSampleAnswers,
                            isAmber: amber == .draft(.writer(proposal.id)),
                            onAccept: { writer.accept(proposal) },
                            onEdit: { writer.edit(proposal) },
                            onDismiss: { writer.dismiss(proposal) }
                        )
                    }
                }
                .transition(.opacity)
            }
            ForEach(tools.ruleProposals(for: section)) { proposal in
                RuleDraft(proposal: proposal, isAmber: amber == .draft(.rule(proposal.id)), tools: tools)
                    .transition(.opacity)
            }
            if let decision = writer.recent, let proposal = writer.proposal(decision.proposalID),
               proposal.task.section == section {
                UndoLine(text: Self.undoText(decision, task: proposal.task), onUndo: writer.undo)
                    .transition(.opacity)
            }
            if let decision = tools.recent, decision.proposal.section == section {
                UndoLine(
                    text: decision.applied == nil ? "Rewrite dismissed." : "Rewrite accepted.",
                    onUndo: tools.undo
                )
                .transition(.opacity)
            }
            if tools.showsFlags {
                SectionFlags(section: section, tools: tools, writer: writer)
                    .transition(.opacity)
            }
        }
    }

    static func undoText(_ decision: WriterModel.Decision, task: WriterTask) -> String {
        switch decision.status {
        case .dismissed: "\(task.label.prefix(1).uppercased() + task.label.dropFirst()) dismissed."
        case _ where task.isNote: "Note put away."
        case _ where task == .alternateHooks: "Hook replaced."
        default: "Added to your \(task.section.title.lowercased())."
        }
    }
}

// MARK: - The Writer's line

/// The Writer's tint line down the leading edge: not the creator's yet.
private struct DraftRule: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(.leading, Theme.Space.base)
            .overlay(alignment: .leading) {
                Rectangle()
                    .fill(Teammate.writer.tint.opacity(Theme.Page.draftRuleOpacity))
                    .frame(width: Theme.Size.marginRule)
                    .accessibilityHidden(true)
            }
    }
}

extension View {
    fileprivate func draftRule() -> some View { modifier(DraftRule()) }
}

/// "Writer · Next beat", and "Sample" for the mock team.
private struct DraftHeader: View {
    let label: String
    let isSample: Bool

    var body: some View {
        HStack(spacing: Theme.Space.sm) {
            TeammateGlyph(teammate: .writer)
            Text("\(Teammate.writer.roleName) · \(label)")
                .font(Theme.Font.caption.weight(.semibold))
                .foregroundStyle(Teammate.writer.tint)
            if isSample {
                Text("Sample")
                    .font(Theme.Font.eyebrow)
                    .foregroundStyle(Theme.Palette.textMuted)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Draft by the \(Teammate.writer.roleName): \(label)" + (isSample ? ". Sample answer" : ""))
    }
}

/// The part every draft shows: who, where it goes, the label, the text and why.
private struct DraftBody: View {
    let contribution: Contribution
    let task: WriterTask
    let isSample: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            DraftHeader(label: task.label, isSample: isSample)
            if let placement = ScriptReview.placement(for: task) {
                Text(placement)
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            InsightBadge(kind: contribution.kind, confidence: contribution.confidence)
            // SF Pro, whatever the page's style: the creator's own words are
            // set apart until Accept makes these theirs.
            Text(contribution.body)
                .font(Theme.Font.writingSans)
                .foregroundStyle(Theme.Palette.text)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
            EvidenceLine(evidence: contribution.evidence)
        }
    }
}

// MARK: - Streaming

private struct StreamingDraft: View {
    let inFlight: WriterModel.InFlight

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            DraftHeader(label: inFlight.task.label, isSample: false)
            if let partial = inFlight.partial, let kind = partial.kind, let confidence = partial.confidence {
                InsightBadge(kind: kind, confidence: confidence)
            }
            if let body = inFlight.partial?.body, !body.isEmpty {
                StreamingText(text: body, font: Theme.Font.writingSans)
            }
        }
        .draftRule()
        .accessibilityElement(children: .contain)
    }
}

// MARK: - A draft

private struct InlineDraft: View {
    let proposal: WriterModel.Proposal
    let isSample: Bool
    let isAmber: Bool
    let onAccept: () -> Void
    let onEdit: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            DraftBody(contribution: proposal.contribution, task: proposal.task, isSample: isSample)
            DraftActions(isAmber: isAmber, acceptTitle: "Accept", onAccept: onAccept, onEdit: onEdit, onDismiss: onDismiss)
            if !proposal.isSaved {
                Label("Only on this screen. The video's room couldn't be reached.", systemImage: "icloud.slash")
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .draftRule()
        .accessibilityElement(children: .contain)
    }
}

/// Accept (amber only for the page's first waiting draft), Edit, Dismiss.
private struct DraftActions: View {
    let isAmber: Bool
    let acceptTitle: String
    let onAccept: () -> Void
    var onEdit: (() -> Void)?
    let onDismiss: () -> Void

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Theme.Space.sm) { buttons }
            VStack(alignment: .leading, spacing: Theme.Space.sm) { buttons }
        }
    }

    @ViewBuilder
    private var buttons: some View {
        if isAmber {
            Button(acceptTitle, action: onAccept).buttonStyle(.creatorPrimary)
        } else {
            Button(acceptTitle, action: onAccept).buttonStyle(.creatorSecondary)
        }
        if let onEdit {
            Button("Edit", action: onEdit).buttonStyle(.creatorQuiet)
        }
        Button("Dismiss", action: onDismiss)
            .buttonStyle(.creatorQuiet)
            .accessibilityHint("You can undo it for a few seconds")
    }
}

// MARK: - Hooks

private struct HooksDeck: View {
    let writer: WriterModel
    let isAmber: Bool

    var body: some View {
        ProposalDeck(
            items: writer.hookOptions,
            noun: "hook",
            primaryTitle: "Use This Hook",
            prominence: isAmber ? .primary : .secondary,
            compareText: \.contribution.body,
            onPrimary: writer.accept,
            onEdit: writer.edit,
            onSkip: writer.dismiss
        ) { proposal in
            DraftBody(contribution: proposal.contribution, task: proposal.task, isSample: writer.usesSampleAnswers)
        }
        .draftRule()
    }
}

// MARK: - Margin note

/// A note with nothing to apply: pacing, payoff. "Got It" puts it away.
private struct MarginNote: View {
    let proposal: WriterModel.Proposal
    let isSample: Bool
    let onGotIt: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            DraftHeader(label: proposal.task.label, isSample: isSample)
            InsightBadge(kind: proposal.contribution.kind, confidence: proposal.contribution.confidence)
            Text(proposal.contribution.body)
                .font(Theme.Font.body)
                .foregroundStyle(Theme.Palette.text)
                .fixedSize(horizontal: false, vertical: true)
            EvidenceLine(evidence: proposal.contribution.evidence)
            Button("Got It", action: onGotIt)
                .buttonStyle(.creatorQuiet)
                .accessibilityHint("Puts the note away. It doesn't change your script.")
        }
        .draftRule()
        .accessibilityElement(children: .contain)
    }
}

// MARK: - Rules

/// A rewrite by rules, not AI: before it goes in, what changed.
private struct RuleDraft: View {
    let proposal: ScriptToolsModel.RuleProposal
    let isAmber: Bool
    let tools: ScriptToolsModel

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            Label("Tightened by rules, not AI", systemImage: "scissors")
                .font(Theme.Font.caption.weight(.semibold))
                .foregroundStyle(Theme.Palette.textMuted)
            Text("Replaces \u{201C}\(ScriptReview.clip(proposal.original))\u{201D}")
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.textMuted)
                .fixedSize(horizontal: false, vertical: true)
            InsightBadge(kind: .recommendation, confidence: .medium)
            Text(proposal.result.text)
                .font(Theme.Font.writingSans)
                .foregroundStyle(Theme.Palette.text)
                .fixedSize(horizontal: false, vertical: true)
            ForEach(proposal.result.changes, id: \.self) { change in
                Text(change)
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
            }
            DraftActions(
                isAmber: isAmber, acceptTitle: "Accept",
                onAccept: { tools.accept(proposal) }, onDismiss: { tools.dismiss(proposal) }
            )
        }
        .padding(.leading, Theme.Space.base)
        .overlay(alignment: .leading) {
            Rectangle()
                .fill(Theme.Palette.border)
                .frame(width: Theme.Size.marginRule)
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .contain)
    }
}

#Preview("Drafts on the page") {
    @Previewable @State var state: (WriterModel, ScriptToolsModel) = {
        let api = MockCreatorAPI(latency: .zero)
        let editor = ScriptEditorModel(script: SampleData.scripts[0], api: api, onSaved: { _ in })
        let tools = ScriptToolsModel(editor: editor)
        tools.tightenWithRules(.init(section: .hook, text: "I really just want to show you the graph in order to explain it."))
        return (WriterModel(editor: editor, api: api, engine: MockTeamEngine(wordDelay: .zero)), tools)
    }()
    let pending = ScriptReview.pending(writer: state.0.reviewDrafts, rules: state.1.reviewDrafts)
    ScrollView {
        VStack(alignment: .leading, spacing: Theme.Page.sectionGap) {
            SectionDrafts(section: .hook, writer: state.0, tools: state.1, amber: ScriptReview.amber(pending: pending, hasNextStep: false))
            SectionDrafts(section: .body, writer: state.0, tools: state.1, amber: ScriptReview.amber(pending: pending, hasNextStep: false))
        }
        .padding(Theme.Page.margin)
    }
    .background(Theme.Palette.background)
    .task {
        state.0.run(.alternateHooks)
        while state.0.isBusy { try? await Task.sleep(for: .milliseconds(50)) }
        state.0.run(.pacingNote(.body))
        while state.0.isBusy { try? await Task.sleep(for: .milliseconds(50)) }
        state.0.run(.nextBeat(.body))
    }
    .preferredColorScheme(.dark)
}
