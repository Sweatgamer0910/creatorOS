//
//  SectionToolsInline.swift
//  CreatorOS
//
//  What the script tools show under a section, above the Writer's margin:
//  the "Tighten this" bar for selected text, rule-based rewrites waiting
//  for Accept, and flagged generic lines. Rules always work; the Writer's
//  options appear only when Apple Intelligence is ready.
//

import SwiftUI

struct SectionToolsInline: View {
    let section: ScriptSection
    let tools: ScriptToolsModel
    let writer: WriterModel

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            if let selection = tools.selection(in: section) {
                TightenSelectionBar(selection: selection, tools: tools, writer: writer)
                    .transition(.opacity)
            }
            ForEach(tools.ruleProposals(for: section)) { proposal in
                RuleProposalCard(proposal: proposal, tools: tools)
                    .transition(.opacity)
            }
            let flags = tools.flags(in: section)
            if tools.showsFlags {
                FlagsPanel(section: section, flags: flags, tools: tools, writer: writer)
                    .transition(.opacity)
            }
        }
    }
}

// MARK: - Tighten this

/// Shown while text is selected in the section.
private struct TightenSelectionBar: View {
    let selection: ScriptToolsModel.Selection
    let tools: ScriptToolsModel
    let writer: WriterModel

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            HStack(alignment: .firstTextBaseline) {
                SectionHeader("Tighten This")
                Spacer(minLength: Theme.Space.sm)
                Button {
                    tools.selection = nil
                } label: {
                    Image(systemName: "xmark")
                        .frame(minWidth: Theme.Size.minTapTarget, minHeight: Theme.Size.minTapTarget)
                }
                .foregroundStyle(Theme.Palette.textMuted)
                .accessibilityLabel("Close Tighten")
            }
            Text("\u{201C}\(selection.text)\u{201D}")
                .font(Theme.Font.body)
                .foregroundStyle(Theme.Palette.textMuted)
                .lineLimit(3)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Theme.Space.sm) { buttons }
                VStack(alignment: .leading, spacing: Theme.Space.sm) { buttons }
            }
        }
        .cardSurface()
    }

    @ViewBuilder
    private var buttons: some View {
        Button("Cut Filler (Rules)") { tools.tightenWithRules(selection) }
            .buttonStyle(.creatorSecondary)
            .accessibilityHint("Cuts filler words and wordy phrases. No AI.")
        if writer.availability.isReady {
            Button("Ask the Writer") {
                writer.run(.tighten(selection.section, paragraph: selection.text))
                tools.selection = nil
            }
            .buttonStyle(.creatorSecondary)
            .disabled(writer.isBusy)
            .accessibilityHint("The Writer proposes a shorter version")
        }
    }
}

// MARK: - Rule proposals

/// A rewrite by rules: before and after, what changed, Accept or Dismiss.
private struct RuleProposalCard: View {
    let proposal: ScriptToolsModel.RuleProposal
    let tools: ScriptToolsModel

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            AdaptiveHStack(spacing: Theme.Space.sm) {
                SectionHeader("Tightened by Rules, Not AI")
                InsightBadge(kind: .recommendation, confidence: .medium)
            }
            Text(proposal.result.text)
                .font(Theme.Font.bodyLarge)
                .foregroundStyle(Theme.Palette.text)
                .fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                ForEach(proposal.result.changes, id: \.self) { change in
                    Text(change)
                        .font(Theme.Font.caption)
                        .foregroundStyle(Theme.Palette.textMuted)
                }
            }
            HStack(spacing: Theme.Space.sm) {
                Button("Accept") { tools.accept(proposal) }
                    .buttonStyle(.creatorPrimary)
                Button("Dismiss") { tools.dismiss(proposal) }
                    .buttonStyle(.creatorSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
        .accessibilityElement(children: .contain)
    }
}

// MARK: - Flagged lines

private struct FlagsPanel: View {
    let section: ScriptSection
    let flags: [LineFlag]
    let tools: ScriptToolsModel
    let writer: WriterModel

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            AdaptiveHStack(spacing: Theme.Space.sm) {
                SectionHeader(flags.isEmpty ? "No Generic Lines" : "\(flags.count) Generic \(flags.count == 1 ? "Line" : "Lines")")
                if !flags.isEmpty {
                    // What the rules found is counted, not guessed.
                    InsightBadge(kind: .fact, confidence: .high)
                }
            }
            if flags.isEmpty {
                Text("No stock phrases, filler openers or repeated words in the \(section.title.lowercased()).")
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(flags) { flag in
                FlagRow(flag: flag, tools: tools, writer: writer)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }
}

private struct FlagRow: View {
    let flag: LineFlag
    let tools: ScriptToolsModel
    let writer: WriterModel

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            Text(flag.detail)
                .font(Theme.Font.body.weight(.medium))
                .foregroundStyle(Theme.Palette.text)
            Text("\u{201C}\(flag.line)\u{201D}")
                .font(Theme.Font.body)
                .foregroundStyle(Theme.Palette.textMuted)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: Theme.Space.base) {
                if flag.rule == .fillerOpener {
                    Button("Cut the Opener") { tools.removeOpener(flag) }
                        .accessibilityHint("Proposes the line without its opener. No AI.")
                }
                if writer.availability.isReady {
                    Button("Ask the Writer") {
                        writer.run(.fixLine(flag.section, line: flag.line, issue: flag.issue))
                    }
                    .disabled(writer.isBusy)
                    .accessibilityHint("The Writer proposes a less generic version")
                }
            }
            .font(Theme.Font.caption.weight(.medium))
            .foregroundStyle(Teammate.writer.tint)
            .frame(minHeight: Theme.Size.minTapTarget)
        }
        .accessibilityElement(children: .contain)
    }
}

#Preview("Section tools") {
    @Previewable @State var state: (ScriptToolsModel, WriterModel) = {
        var script = SampleData.scripts[0]
        script.hook = "So basically, in this video I want to show you the graph. Let's dive in, because the graph is wild."
        let api = MockCreatorAPI(latency: .zero)
        let editor = ScriptEditorModel(script: script, api: api, onSaved: { _ in })
        let tools = ScriptToolsModel(editor: editor)
        tools.showsFlags = true
        tools.selection = .init(section: .hook, text: "I really just want to show you the graph in order to explain it.")
        tools.tightenWithRules(.init(section: .hook, text: "I really just want to show you the graph in order to explain it."))
        tools.selection = .init(section: .hook, text: "Let's dive in, because the graph is wild.")
        return (tools, WriterModel(editor: editor, api: api, engine: MockTeamEngine(wordDelay: .zero)))
    }()
    ScrollView {
        SectionToolsInline(section: .hook, tools: state.0, writer: state.1)
            .padding(Theme.Space.base)
    }
    .background(Theme.Palette.background)
    .preferredColorScheme(.dark)
}
