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
    @State private var model: ScriptEditorModel?

    var body: some View {
        Group {
            if let model {
                ScriptEditor(model: model)
            } else {
                Theme.Palette.background.ignoresSafeArea()
            }
        }
        .task {
            if model == nil {
                model = ScriptEditorModel(script: script, api: api, onSaved: onSaved)
            }
        }
    }
}

private struct ScriptEditor: View {
    @Bindable var model: ScriptEditorModel

    @State private var isShowingTeleprompter = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.base) {
                ScriptEditorHeader(model: model)

                ForEach(ScriptSection.allCases) { section in
                    ScriptSectionCard(
                        section: section,
                        text: $model.draft[dynamicMember: section.text],
                        isComplete: $model.draft[dynamicMember: section.isComplete],
                        wordCount: model.draft.wordCount(of: section),
                        isFocused: model.focusedSection == section,
                        isCollapsed: model.focusedSection.map { $0 != section } ?? false,
                        onToggleFocus: { toggleFocus(on: section) }
                    )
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
