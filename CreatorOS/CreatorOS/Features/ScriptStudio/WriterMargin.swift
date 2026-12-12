//
//  WriterMargin.swift
//  CreatorOS
//
//  The Writer's margin under each script section, like a co-writer's notes
//  beside the page: the "Ask the Writer" menu, the draft being written
//  (presence pill and streaming text), and its proposals as
//  ContributionCards. Nothing here edits the section until Accept or Edit.
//

import SwiftUI

struct WriterMargin: View {
    let section: ScriptSection
    /// The section's current text, for which jobs make sense right now.
    let script: Script
    let writer: WriterModel

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            // TeamUnavailableView replaces the controls (see ScriptEditor);
            // proposals already made stay visible either way.
            if writer.availability.isReady {
                WriterMenu(section: section, script: script, writer: writer)
                // Only when Private Cloud Compute is on (off by default):
                // the framework's quota status, never a made-up count.
                if let usage = PrivateCloudUsage.summary {
                    Label(usage, systemImage: "cloud")
                        .font(Theme.Font.muted)
                        .foregroundStyle(Theme.Palette.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if let inFlight = writer.inFlight(for: section) {
                WriterDraftInProgress(inFlight: inFlight, onStop: writer.stop)
                    .transition(.opacity)
            }
            ForEach(writer.proposals(for: section)) { proposal in
                WriterProposalView(proposal: proposal, writer: writer)
                    .transition(.opacity)
            }
        }
        .padding(.leading, Theme.Space.base)
        .overlay(alignment: .leading) {
            Rectangle()
                .fill(Teammate.writer.tint.opacity(0.35))
                .frame(width: Theme.Size.marginRule)
                .accessibilityHidden(true)
        }
    }
}

// MARK: - Menu

/// Every job for this section, each one small enough for the on-device model.
private struct WriterMenu: View {
    let section: ScriptSection
    let script: Script
    let writer: WriterModel

    private var text: String { script[keyPath: section.text] }
    private var hasText: Bool { !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    /// Paragraphs to pick from for "Tighten", one per line of the section.
    private var paragraphs: [String] {
        text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    var body: some View {
        Menu {
            Button("Outline Beats", systemImage: "list.bullet") {
                writer.run(.outline(section))
            }
            Button(hasText ? "Draft the Next Beat" : "Draft the First Beat", systemImage: "text.append") {
                writer.run(.nextBeat(section))
            }
            if section == .hook {
                Button("Three Alternate Hooks", systemImage: "square.stack") {
                    writer.run(.alternateHooks)
                }
            }
            tightenMenu
            Divider()
            Button("Note on Pacing", systemImage: "metronome") {
                writer.run(.pacingNote(section))
            }
            .disabled(!hasText)
            if section == .outro {
                Button("Does It Pay Off the Hook?", systemImage: "arrow.uturn.backward") {
                    writer.run(.payoffNote)
                }
                .disabled(!hasText || script.hook.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        } label: {
            Label("Ask the Writer", systemImage: Teammate.writer.systemImage)
                .font(Theme.Font.caption.weight(.medium))
                .foregroundStyle(writer.isBusy ? Theme.Palette.textMuted : Teammate.writer.tint)
                .frame(minHeight: Theme.Size.minTapTarget)
                .contentShape(Rectangle())
        }
        .disabled(writer.isBusy)
        .accessibilityLabel("Ask the Writer about the \(section.title.lowercased())")
        .accessibilityHint(writer.isBusy ? "The Writer is busy with another job" : "")
    }

    private var tightenMenu: some View {
        Menu("Tighten a Paragraph", systemImage: "arrow.down.right.and.arrow.up.left") {
            ForEach(Array(paragraphs.enumerated()), id: \.offset) { _, paragraph in
                Button(Self.preview(of: paragraph)) {
                    writer.run(.tighten(section, paragraph: paragraph))
                }
            }
        }
        .disabled(paragraphs.isEmpty)
    }

    /// The start of a paragraph, so it can be recognized in a menu.
    private static func preview(of paragraph: String) -> String {
        let limit = 48
        return paragraph.count <= limit ? paragraph : String(paragraph.prefix(limit)) + "…"
    }
}

// MARK: - Draft in progress

/// "Writer is outlining the hook…", then the text arriving line by line.
private struct WriterDraftInProgress: View {
    let inFlight: WriterModel.InFlight
    let onStop: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            HStack(spacing: Theme.Space.sm) {
                TeammatePresence(
                    teammate: .writer,
                    activity: inFlight.task.activity,
                    target: inFlight.task.presenceTarget
                )
                Spacer(minLength: Theme.Space.sm)
                Button("Stop", action: onStop)
                    .font(Theme.Font.caption.weight(.medium))
                    .foregroundStyle(Theme.Palette.textMuted)
                    .frame(minWidth: Theme.Size.minTapTarget, minHeight: Theme.Size.minTapTarget)
                    .accessibilityLabel("Stop the Writer")
            }
            if let partial = inFlight.partial, let kind = partial.kind, let confidence = partial.confidence {
                InsightBadge(kind: kind, confidence: confidence)
            }
            if let body = inFlight.partial?.body, !body.isEmpty {
                StreamingText(text: body)
            }
        }
        .cardSurface()
    }
}

// MARK: - Proposal

private struct WriterProposalView: View {
    let proposal: WriterModel.Proposal
    let writer: WriterModel

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            Eyebrow(text: proposal.task.label)
            ContributionCard(
                contribution: proposal.contribution,
                isSample: writer.usesSampleAnswers,
                acceptTitle: proposal.task.isNote ? "Got It" : "Accept",
                allowsEdit: !proposal.task.isNote,
                onAccept: { writer.accept(proposal) },
                onEdit: { writer.edit(proposal) },
                onDismiss: { writer.dismiss(proposal) }
            )
            if !proposal.isSaved {
                Label("Only on this screen. The video's room couldn't be reached.", systemImage: "icloud.slash")
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
            }
        }
    }
}

#Preview("Writer margin") {
    @Previewable @State var writer: WriterModel = {
        let api = MockCreatorAPI(latency: .zero)
        let editor = ScriptEditorModel(script: SampleData.scripts[0], api: api, onSaved: { _ in })
        return WriterModel(editor: editor, api: api, engine: MockTeamEngine(wordDelay: .milliseconds(60)))
    }()
    ScrollView {
        WriterMargin(section: .hook, script: SampleData.scripts[0], writer: writer)
            .padding(Theme.Space.base)
    }
    .background(Theme.Palette.background)
    .task { writer.run(.alternateHooks) }
    .preferredColorScheme(.dark)
}
