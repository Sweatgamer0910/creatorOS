//
//  MatchStyleSheet.swift
//  CreatorOS
//
//  "Match my style". First, without AI: how one section compares with the
//  way the creator usually writes, counted in code across their past
//  scripts (Facts). Then, when Apple Intelligence is ready, the Writer
//  rewrites that section using short excerpts from two past scripts as
//  examples. The rewrite arrives in the section's margin as a proposal.
//

import SwiftUI

struct MatchStyleSheet: View {
    let tools: ScriptToolsModel
    let writer: WriterModel
    @State private var section: ScriptSection = .hook
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.base) {
                    Picker("Section", selection: $section) {
                        ForEach(ScriptSection.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)

                    switch tools.styleState {
                    case .loading:
                        ProgressView()
                            .frame(maxWidth: .infinity, minHeight: Theme.Size.readableText)
                            .accessibilityLabel("Reading your past scripts")
                    case .needsMoreScripts(let have):
                        EmptyStateView(
                            systemImage: "person.text.rectangle",
                            title: "Needs two past scripts",
                            message: "Match My Style learns from two of your other scripts with at least \(StyleProfile.minimumWords) words each. You have \(have). Write \(StyleExamples.count - have) more, then come back."
                        )
                    case .ready:
                        StyleComparisonCard(
                            section: section,
                            sectionStyle: tools.style(of: section),
                            usual: tools.usualStyle,
                            scriptCount: tools.pastScripts.count
                        )
                        rewriteCard
                    }
                }
                .padding(Theme.Space.base)
            }
            .background(Theme.Palette.background)
            .navigationTitle("Match My Style")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .task { await tools.loadPastScripts() }
        }
    }

    @ViewBuilder
    private var rewriteCard: some View {
        if writer.availability.isReady {
            VStack(alignment: .leading, spacing: Theme.Space.md) {
                SectionHeader("Ask the Writer")
                Text("The Writer rewrites the \(section.title.lowercased()) to sound like you, using short excerpts from \(examplesDescription) as examples. It keeps your points and adds nothing new. The rewrite waits in the margin for you to accept.")
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
                Button {
                    writer.run(.matchStyle(section, examples: tools.examples))
                    dismiss()
                } label: {
                    Text("Rewrite in My Style").frame(maxWidth: .infinity)
                }
                .buttonStyle(.creatorPrimary)
                .disabled(writer.isBusy || tools.style(of: section) == nil)
            }
            .cardSurface()
        } else {
            TeamUnavailableView(availability: writer.availability, onRetry: writer.refreshAvailability)
        }
    }

    private var examplesDescription: String {
        let titles = tools.exampleScripts.map { "\u{201C}\($0.title)\u{201D}" }
        return titles.count == 2 ? "\(titles[0]) and \(titles[1])" : "two past scripts"
    }
}

/// The counts, side by side: only where this section differs noticeably.
private struct StyleComparisonCard: View {
    let section: ScriptSection
    let sectionStyle: StyleProfile?
    let usual: StyleProfile?
    let scriptCount: Int

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            AdaptiveHStack(spacing: Theme.Space.sm) {
                SectionHeader("Counted by Rules, Not AI")
                InsightBadge(kind: .fact, confidence: .high)
            }
            if let sectionStyle, let usual {
                let differences = sectionStyle.differences(from: usual)
                if differences.isEmpty {
                    Text("The \(section.title.lowercased()) already reads like your past scripts: similar sentence length, contractions, questions and talking to \u{201C}you\u{201D}.")
                        .font(Theme.Font.body)
                        .foregroundStyle(Theme.Palette.text)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    ForEach(differences, id: \.self) { line in
                        Label(line, systemImage: "arrow.left.arrow.right")
                            .font(Theme.Font.body)
                            .foregroundStyle(Theme.Palette.text)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            } else {
                Text("The \(section.title.lowercased()) needs at least \(StyleProfile.minimumWords) words to compare.")
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Palette.textMuted)
            }
            Text("Compared with \(scriptCount) past \(scriptCount == 1 ? "script" : "scripts") on this account.")
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.textMuted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }
}

#Preview("Match my style") {
    @Previewable @State var state: (ScriptToolsModel, WriterModel) = {
        let api = MockCreatorAPI(latency: .zero)
        var script = SampleData.scripts[0]
        script.body = String(repeating: "Week one was a long, slow grind that taught me more about consistency than any course I have ever taken in my life. ", count: 4)
        let editor = ScriptEditorModel(script: script, api: api, onSaved: { _ in })
        return (ScriptToolsModel(editor: editor), WriterModel(editor: editor, api: api, engine: MockTeamEngine(wordDelay: .zero)))
    }()
    MatchStyleSheet(tools: state.0, writer: state.1)
        .preferredColorScheme(.dark)
}
