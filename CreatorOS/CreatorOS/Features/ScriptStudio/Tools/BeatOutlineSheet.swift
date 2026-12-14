//
//  BeatOutlineSheet.swift
//  CreatorOS
//
//  The beat outline: every paragraph of the script as one beat, under its
//  section. Drag a beat to reorder it, within a section or into another;
//  the script's text is rearranged in code as it moves (ScriptBeats),
//  never reworded. VoiceOver users get Move Up and Move Down actions.
//

import SwiftUI

struct BeatOutlineSheet: View {
    @Bindable var editor: ScriptEditorModel
    @Environment(\.dismiss) private var dismiss

    private var rows: [ScriptBeats.Row] { ScriptBeats.rows(for: editor.draft) }

    var body: some View {
        NavigationStack {
            List {
                if ScriptBeats.beats(in: editor.draft).isEmpty {
                    EmptyStateView(
                        systemImage: "list.bullet.indent",
                        title: "No beats yet",
                        message: "Each paragraph you write becomes a beat here. Write a few, then come back to drag them into a new order."
                    )
                    .listRowBackground(Color.clear)
                } else {
                    ForEach(rows) { row in
                        rowView(row)
                    }
                    .onMove(perform: move)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.Palette.background)
            .environment(\.editMode, .constant(.active))
            .navigationTitle("Beat Outline")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom) {
                Text("Drag a beat to move it. Your words stay exactly as written.")
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .frame(maxWidth: .infinity)
                    .padding(Theme.Space.base)
                    .background(Theme.Palette.background)
            }
        }
        .sensoryFeedback(.selection, trigger: editor.draft)
    }

    @ViewBuilder
    private func rowView(_ row: ScriptBeats.Row) -> some View {
        switch row {
        case .header(let section):
            Text(section.title)
                .font(Theme.Font.h3)
                .foregroundStyle(Theme.Palette.text)
                .accessibilityAddTraits(.isHeader)
                .moveDisabled(true)
                .listRowBackground(Theme.Palette.background)
        case .beat(let beat):
            BeatRow(beat: beat)
                .listRowBackground(Theme.Palette.surface)
                .accessibilityActions {
                    Button("Move Up") { step(beat, by: -1) }
                    Button("Move Down") { step(beat, by: 1) }
                }
        }
    }

    private func move(from source: IndexSet, to destination: Int) {
        editor.draft = ScriptBeats.applying(ScriptBeats.moving(rows, from: source, to: destination), to: editor.draft)
    }

    /// One row up or down; passing a header moves the beat into the
    /// neighboring section.
    private func step(_ beat: OutlineBeat, by offset: Int) {
        let current = rows
        guard let index = current.firstIndex(of: .beat(beat)) else { return }
        // onMove's destination is "insert before this index" in the
        // original rows, so moving down skips one extra.
        let destination = offset < 0 ? index - 1 : index + 2
        guard destination >= 0, destination <= current.count else { return }
        move(from: IndexSet(integer: index), to: destination)
    }
}

private struct BeatRow: View {
    let beat: OutlineBeat

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            Text(beat.summary)
                .font(Theme.Font.body)
                .foregroundStyle(Theme.Palette.text)
            Text("\(beat.wordCount) \(beat.wordCount == 1 ? "word" : "words")")
                .font(Theme.Font.mono)
                .foregroundStyle(Theme.Palette.textMuted)
        }
        .padding(.vertical, Theme.Space.xs)
        .accessibilityElement(children: .combine)
    }
}

#Preview("Beat outline") {
    @Previewable @State var editor = ScriptEditorModel(
        script: SampleData.scripts[0], api: MockCreatorAPI(latency: .zero), onSaved: { _ in }
    )
    BeatOutlineSheet(editor: editor)
        .preferredColorScheme(.dark)
}
