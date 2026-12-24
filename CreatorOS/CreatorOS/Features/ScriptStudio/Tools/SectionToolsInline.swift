//
//  SectionToolsInline.swift
//  CreatorOS
//
//  Generic lines the rules flagged in a section, shown under its text when
//  "Flag Generic Lines" is on. "Tighten this" and rules rewrites moved to
//  the Writer bar and the inline drafts (prompt 53).
//

import SwiftUI

/// The flags panel for one section.
struct SectionFlags: View {
    let section: ScriptSection
    let tools: ScriptToolsModel
    let writer: WriterModel

    var body: some View {
        FlagsPanel(section: section, flags: tools.flags(in: section), tools: tools, writer: writer)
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

#Preview("Flags") {
    @Previewable @State var state: (ScriptToolsModel, WriterModel) = {
        var script = SampleData.scripts[0]
        script.hook = "So basically, in this video I want to show you the graph. Let's dive in, because the graph is wild."
        let api = MockCreatorAPI(latency: .zero)
        let editor = ScriptEditorModel(script: script, api: api, onSaved: { _ in })
        let tools = ScriptToolsModel(editor: editor)
        tools.showsFlags = true
        return (tools, WriterModel(editor: editor, api: api, engine: MockTeamEngine(wordDelay: .zero)))
    }()
    ScrollView {
        SectionFlags(section: .hook, tools: state.0, writer: state.1)
            .padding(Theme.Space.base)
    }
    .background(Theme.Palette.background)
    .preferredColorScheme(.dark)
}
