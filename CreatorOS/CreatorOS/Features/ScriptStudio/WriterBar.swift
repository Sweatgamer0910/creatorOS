//
//  WriterBar.swift
//  CreatorOS
//
//  The one Writer bar along the bottom of the script page, in glass (one
//  of the four places DESIGN.md rule 5 allows it). It acts on the section
//  the creator is in, or on the selected text: Next Beat, Tighten, Hooks
//  (in the hook), Pacing, More. While the Writer works it becomes the
//  presence line with Stop. It floats over the page, so nothing on the
//  page moves when it changes.
//

import SwiftUI

struct WriterBar: View {
    let section: ScriptSection
    let script: Script
    let writer: WriterModel
    let tools: ScriptToolsModel
    let onMatchStyle: () -> Void

    var body: some View {
        content
            .padding(.horizontal, Theme.Space.sm)
            .frame(minHeight: Theme.Size.minTapTarget + Theme.Space.sm * 2)
            .studioGlass(in: Capsule(), interactive: true)
            .padding(.horizontal, Theme.Space.base)
            .padding(.bottom, Theme.Space.sm)
    }

    /// True when the bar has something to offer: the Writer is ready or
    /// working, or text is selected (rules work without AI).
    static func isAvailable(section: ScriptSection, writer: WriterModel, tools: ScriptToolsModel) -> Bool {
        writer.isBusy || writer.availability.isReady || tools.selection(in: section) != nil
    }

    @ViewBuilder
    private var content: some View {
        if let inFlight = writer.inFlight {
            WorkingLine(inFlight: inFlight, onStop: writer.stop)
        } else if let selection = tools.selection(in: section) {
            SelectionActions(selection: selection, writer: writer, tools: tools)
        } else if writer.availability.isReady {
            SectionActions(section: section, script: script, writer: writer, onMatchStyle: onMatchStyle)
        }
    }
}

// MARK: - Working

/// "Writer is drafting the next beat of the hook…" and Stop.
private struct WorkingLine: View {
    let inFlight: WriterModel.InFlight
    let onStop: () -> Void

    var body: some View {
        HStack(spacing: Theme.Space.sm) {
            TeammatePresence(teammate: .writer, activity: inFlight.task.activity, target: inFlight.task.presenceTarget)
                .lineLimit(2)
            Spacer(minLength: Theme.Space.xs)
            Button("Stop", systemImage: "stop.fill", action: onStop)
                .labelStyle(.titleAndIcon)
                .font(Theme.Font.caption.weight(.semibold))
                .foregroundStyle(Theme.Palette.text)
                .frame(minWidth: Theme.Size.minTapTarget, minHeight: Theme.Size.minTapTarget)
                .accessibilityLabel("Stop the Writer")
        }
    }
}

// MARK: - The section

private struct SectionActions: View {
    let section: ScriptSection
    let script: Script
    let writer: WriterModel
    let onMatchStyle: () -> Void

    private var text: String { script[keyPath: section.text] }
    private var hasText: Bool { !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    private var name: String { section.title.lowercased() }

    /// One per paragraph of the section, for Tighten.
    private var paragraphs: [String] {
        text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    var body: some View {
        HStack(spacing: 0) {
            BarButton(title: "Next Beat", systemImage: "text.append") {
                writer.run(.nextBeat(section))
            }
            .accessibilityLabel(hasText ? "Draft the next beat of the \(name)" : "Draft the first beat of the \(name)")

            Menu {
                Section("Pick a paragraph, or select text to tighten just that") {
                    ForEach(Array(paragraphs.enumerated()), id: \.offset) { _, paragraph in
                        Button(ScriptReview.clip(paragraph, limit: 48)) {
                            writer.run(.tighten(section, paragraph: paragraph))
                        }
                    }
                }
            } label: {
                BarLabel(title: "Tighten", systemImage: "arrow.down.right.and.arrow.up.left")
            }
            .disabled(paragraphs.isEmpty)
            .accessibilityLabel("Tighten a paragraph of the \(name)")

            if section == .hook {
                BarButton(title: "Hooks", systemImage: "square.stack") {
                    writer.run(.alternateHooks)
                }
                .accessibilityLabel("Three alternate hooks")
            }

            BarButton(title: "Pacing", systemImage: "metronome") {
                writer.run(.pacingNote(section))
            }
            .disabled(!hasText)
            .accessibilityLabel("A note on the pacing of the \(name)")

            more
        }
        .tint(Teammate.writer.tint)
    }

    private var more: some View {
        Menu {
            Section("The Writer, on the \(name)") {
                Button("Outline Beats", systemImage: "list.bullet") { writer.run(.outline(section)) }
                if section == .outro {
                    Button("Does It Pay Off the Hook?", systemImage: "arrow.uturn.backward") {
                        writer.run(.payoffNote)
                    }
                    .disabled(!hasText || script.hook.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                Button("Match My Style", systemImage: "person.text.rectangle", action: onMatchStyle)
            }
            // Only when Private Cloud Compute is on (off by default): the
            // framework's quota status, never a made-up count.
            if let usage = PrivateCloudUsage.summary {
                Section(usage) {}
            }
        } label: {
            BarLabel(title: "More", systemImage: "ellipsis")
        }
        .accessibilityLabel("More from the Writer")
    }
}

// MARK: - The selection

/// With text selected: tighten just that, by the Writer or by rules.
private struct SelectionActions: View {
    let selection: ScriptToolsModel.Selection
    let writer: WriterModel
    let tools: ScriptToolsModel

    var body: some View {
        HStack(spacing: 0) {
            Text("Selection")
                .font(Theme.Font.caption.weight(.medium))
                .foregroundStyle(Theme.Palette.textMuted)
                .padding(.leading, Theme.Space.sm)
                .accessibilityLabel("Acting on the selected text: \(ScriptReview.clip(selection.text))")
            Spacer(minLength: Theme.Space.xs)
            if writer.availability.isReady {
                BarButton(title: "Tighten", systemImage: Teammate.writer.systemImage) {
                    writer.run(.tighten(selection.section, paragraph: selection.text))
                    tools.selection = nil
                }
                .accessibilityLabel("Ask the Writer to tighten the selection")
            }
            BarButton(title: "Cut Filler", systemImage: "scissors") {
                tools.tightenWithRules(selection)
            }
            .accessibilityLabel("Cut filler from the selection, by rules, not AI")
            BarButton(title: "Close", systemImage: "xmark") {
                tools.selection = nil
            }
            .accessibilityLabel("Stop acting on the selection")
        }
        .tint(Teammate.writer.tint)
    }
}

// MARK: - Buttons

private struct BarButton: View {
    let title: String
    let systemImage: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            BarLabel(title: title, systemImage: systemImage)
        }
        .buttonStyle(.plain)
    }
}

/// The glyph over a short word; just the glyph when the words don't fit
/// (large text sizes). VoiceOver always hears the full label.
private struct BarLabel: View {
    let title: String
    let systemImage: String
    @Environment(\.isEnabled) private var isEnabled
    @ScaledMetric(relativeTo: .subheadline) private var glyph = Theme.Size.barGlyph

    private var image: some View {
        Image(systemName: systemImage)
            .font(Theme.Font.body)
            .frame(height: glyph)
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            VStack(spacing: Theme.Space.xs / 2) {
                image
                Text(title).font(Theme.Font.muted).lineLimit(1)
            }
            image
        }
        .foregroundStyle(Teammate.writer.tint.opacity(isEnabled ? 1 : Theme.Emphasis.disabledQuiet))
        .frame(maxWidth: .infinity, minHeight: Theme.Size.minTapTarget)
        .contentShape(Rectangle())
    }
}

#Preview("Writer bar") {
    @Previewable @State var state: (WriterModel, ScriptToolsModel, WriterModel) = {
        let api = MockCreatorAPI(latency: .zero)
        let editor = ScriptEditorModel(script: SampleData.scripts[0], api: api, onSaved: { _ in })
        let selecting = ScriptToolsModel(editor: editor)
        let working = WriterModel(editor: editor, api: api, engine: MockTeamEngine(wordDelay: .seconds(1)))
        return (WriterModel(editor: editor, api: api, engine: MockTeamEngine(wordDelay: .zero)), selecting, working)
    }()
    let script = SampleData.scripts[0]
    VStack(spacing: Theme.Space.lg) {
        WriterBar(section: .hook, script: script, writer: state.0, tools: ScriptToolsModel(editor: ScriptEditorModel(script: script, api: MockCreatorAPI(latency: .zero), onSaved: { _ in })), onMatchStyle: {})
        WriterBar(section: .body, script: script, writer: state.0, tools: state.1, onMatchStyle: {})
        WriterBar(section: .hook, script: script, writer: state.0, tools: state.1, onMatchStyle: {})
        WriterBar(section: .hook, script: script, writer: state.2, tools: state.1, onMatchStyle: {})
    }
    .frame(maxHeight: .infinity)
    .background(Theme.Palette.background)
    .task {
        state.1.selection = .init(section: .hook, text: String(script.hook.prefix(20)))
        state.2.run(.nextBeat(.hook))
    }
    .preferredColorScheme(.dark)
}
