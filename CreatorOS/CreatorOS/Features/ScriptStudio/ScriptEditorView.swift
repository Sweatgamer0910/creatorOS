//
//  ScriptEditorView.swift
//  CreatorOS
//
//  Edit one script: title, the four sections with word counts and "mark
//  complete", focus mode, autosave, and the way into the teleprompter.
//

import SwiftUI

struct ScriptEditorView: View {
    let script: Script
    let onSaved: (Script) -> Void

    @Environment(\.creatorAPI) private var api
    @Environment(\.teamEngine) private var engine
    @State private var model: ScriptEditorModel?
    @State private var writer: WriterModel?

    var body: some View {
        Group {
            if let model, let writer {
                ScriptEditor(model: model, writer: writer)
            } else {
                Theme.Palette.background.ignoresSafeArea()
            }
        }
        .task {
            if model == nil {
                let editor = ScriptEditorModel(script: script, api: api, onSaved: onSaved)
                writer = WriterModel(editor: editor, api: api, engine: engine)
                model = editor
            }
        }
    }
}

private struct ScriptEditor: View {
    @Bindable var model: ScriptEditorModel
    @Bindable var writer: WriterModel

    @State private var isShowingTeleprompter = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.base) {
                ScriptEditorHeader(model: model)

                if !writer.availability.isReady {
                    // In place of the Writer's controls; the editor itself
                    // works exactly the same.
                    TeamUnavailableView(availability: writer.availability, onRetry: writer.refreshAvailability)
                }

                ForEach(ScriptSection.allCases) { section in
                    sectionWithMargin(section)
                }

                Button {
                    isShowingTeleprompter = true
                } label: {
                    Label("Start Teleprompter", systemImage: "play.rectangle")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.creatorPrimary)
                .disabled(model.draft.readableSections.isEmpty)
                .padding(.top, Theme.Space.sm)
            }
            .padding(Theme.Space.base)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.Palette.background)
        .navigationTitle("Script")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if model.focusedSection != nil {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Show All") { toggleFocus(on: nil) }
                }
            }
        }
        .onChange(of: model.draft) {
            model.draftChanged()
        }
        .onDisappear {
            // Leaving mid-countdown still saves.
            Task { await model.saveNow() }
        }
        .fullScreenCover(isPresented: $isShowingTeleprompter) {
            TeleprompterView(script: model.draft)
        }
        .alert("The Writer couldn't do that", isPresented: isShowingWriterError, presenting: writer.errorMessage) { _ in
            Button("OK", role: .cancel) {}
        } message: { message in
            Text(message)
        }
        .animation(Theme.Motion.standard(reduceMotion: reduceMotion), value: writer.proposals.count)
        .animation(Theme.Motion.standard(reduceMotion: reduceMotion), value: writer.isBusy)
    }

    /// One section, with the Writer's margin under it unless it's collapsed.
    private func sectionWithMargin(_ section: ScriptSection) -> some View {
        let isCollapsed = model.focusedSection.map { $0 != section } ?? false
        return VStack(alignment: .leading, spacing: Theme.Space.sm) {
            ScriptSectionCard(
                section: section,
                text: $model.draft[dynamicMember: section.text],
                isComplete: $model.draft[dynamicMember: section.isComplete],
                wordCount: model.draft.wordCount(of: section),
                isFocused: model.focusedSection == section,
                isCollapsed: isCollapsed,
                onToggleFocus: { toggleFocus(on: section) }
            )
            if !isCollapsed {
                WriterMargin(section: section, script: model.draft, writer: writer)
            }
        }
    }

    private var isShowingWriterError: Binding<Bool> {
        Binding(get: { writer.errorMessage != nil }, set: { if !$0 { writer.errorMessage = nil } })
    }

    private func toggleFocus(on section: ScriptSection?) {
        withAnimation(Theme.Motion.standard(reduceMotion: reduceMotion)) {
            if let section {
                model.toggleFocus(on: section)
            } else {
                model.exitFocus()
            }
        }
    }
}

/// Title field, the read-time estimate, progress and save status.
private struct ScriptEditorHeader: View {
    @Bindable var model: ScriptEditorModel

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            TextField("Script title", text: $model.draft.title, axis: .vertical)
                .font(Theme.Font.h1)
                .foregroundStyle(Theme.Palette.text)

            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                Text("\(model.draft.readTimeLabel) · \(model.draft.totalWordCount) words")
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Palette.text)
                    .accessibilityLabel("\(model.draft.readTimeAccessibilityLabel), \(model.draft.totalWordCount) words")
                Text("Estimate based on about 150 words per minute.")
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
            }

            HStack(spacing: Theme.Space.sm) {
                SectionProgress(script: model.draft)
                Text("\(model.draft.completedSectionCount) of \(ScriptSection.allCases.count) complete")
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
                Spacer()
                SaveStatusView(state: model.saveState) {
                    Task { await model.saveNow() }
                }
            }
        }
        .padding(.bottom, Theme.Space.sm)
    }
}

/// "Saved", "Saving…", or a retry when it failed.
private struct SaveStatusView: View {
    let state: ScriptEditorModel.SaveState
    let onRetry: () -> Void

    var body: some View {
        switch state {
        case .saved:
            Label("Saved", systemImage: "checkmark")
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.textMuted)
        case .pending, .saving:
            Text("Saving…")
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.textMuted)
        case .needsTitle:
            Text("Add a title to save")
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.danger)
        case .failed:
            Button("Retry Save", action: onRetry)
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.danger)
                .frame(minHeight: Theme.Size.minTapTarget)
                .accessibilityHint("The last change couldn't be saved")
        }
    }
}

#Preview("Editor") {
    NavigationStack {
        ScriptEditorView(script: SampleData.scripts[0], onSaved: { _ in })
    }
    .environment(\.creatorAPI, MockCreatorAPI(latency: .zero))
    .preferredColorScheme(.dark)
}
