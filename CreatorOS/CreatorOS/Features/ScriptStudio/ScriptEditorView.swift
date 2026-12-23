//
//  ScriptEditorView.swift
//  CreatorOS
//
//  Edit one script: title, the four sections with word counts and "mark
//  complete", focus mode, autosave, and the way into the teleprompter.
//  The Tools menu holds the beat outline, generic-line flags, Match My
//  Style and version history; selecting text offers "Tighten this".
//

import SwiftUI

struct ScriptEditorView: View {
    let script: Script
    /// True for a script that was just started: the hook gets the cursor.
    var startsWriting = false
    /// The section that gets the cursor when `startsWriting` (Home's
    /// "Finish the Intro" opens at the intro).
    var startSection: ScriptSection = .hook
    let onSaved: (Script) -> Void

    @Environment(\.creatorAPI) private var api
    @Environment(\.teamEngine) private var engine
    @State private var model: ScriptEditorModel?
    @State private var writer: WriterModel?
    @State private var tools: ScriptToolsModel?

    var body: some View {
        Group {
            if let model, let writer, let tools {
                ScriptEditor(model: model, writer: writer, tools: tools, startsWriting: startsWriting, startSection: startSection)
            } else {
                Theme.Palette.background.ignoresSafeArea()
            }
        }
        .task {
            if model == nil {
                let editor = ScriptEditorModel(script: script, api: api, onSaved: onSaved)
                writer = WriterModel(editor: editor, api: api, engine: engine)
                tools = ScriptToolsModel(editor: editor)
                model = editor
            }
        }
    }
}

private struct ScriptEditor: View {
    @Bindable var model: ScriptEditorModel
    @Bindable var writer: WriterModel
    @Bindable var tools: ScriptToolsModel
    let startsWriting: Bool
    let startSection: ScriptSection

    @State private var isShowingTeleprompter = false
    @State private var openTool: ScriptTool?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.base) {
                    ScriptEditorHeader(model: model)
                        .scrollingTitleHeader()

                    if !writer.availability.isReady {
                        // In place of the Writer's controls; the editor itself
                        // works exactly the same.
                        TeamUnavailableView(availability: writer.availability, onRetry: writer.refreshAvailability)
                    }

                    ForEach(ScriptSection.allCases) { section in
                        sectionWithMargin(section)
                            .id(section)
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
            .onAppear {
                // Opened to finish a later section (Home's next step): start
                // there, with the cursor in it.
                if startsWriting, startSection != ScriptSection.allCases[0] {
                    proxy.scrollTo(startSection, anchor: .top)
                }
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.Palette.background)
        .scrollingNavigationTitle("Script", title: model.draft.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if model.focusedSection != nil {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Show All") { toggleFocus(on: nil) }
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                ScriptToolsMenu(showsFlags: $tools.showsFlags, open: { openTool = $0 })
            }
        }
        .sheet(item: $openTool) { tool in
            switch tool {
            case .outline: BeatOutlineSheet(editor: model)
            case .style: MatchStyleSheet(tools: tools, writer: writer)
            case .versions: VersionHistorySheet(editor: model)
            }
        }
        .alert("Script tools", isPresented: isShowingToolsMessage, presenting: tools.message) { _ in
            Button("OK", role: .cancel) {}
        } message: { message in
            Text(message)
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
        .animation(Theme.Motion.standard(reduceMotion: reduceMotion), value: tools.showsFlags)
        .animation(Theme.Motion.standard(reduceMotion: reduceMotion), value: tools.ruleProposals)
        .animation(Theme.Motion.standard(reduceMotion: reduceMotion), value: tools.selection)
    }

    private var isShowingToolsMessage: Binding<Bool> {
        Binding(get: { tools.message != nil }, set: { if !$0 { tools.message = nil } })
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
                onToggleFocus: { toggleFocus(on: section) },
                onSelectionChange: { text in
                    // A tap elsewhere clears the selection; the bar stays
                    // until it's used or closed, so its buttons can be tapped.
                    if let text { tools.selection = .init(section: section, text: text) }
                },
                startsEditing: startsWriting && section == startSection
            )
            if !isCollapsed {
                SectionToolsInline(section: section, tools: tools, writer: writer)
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

/// The sheets in the Tools menu.
private enum ScriptTool: String, Identifiable {
    case outline, style, versions
    var id: Self { self }
}

/// Every script tool. Each works without AI; Match My Style and the
/// Writer's rewrites add to that when Apple Intelligence is ready.
private struct ScriptToolsMenu: View {
    @Binding var showsFlags: Bool
    let open: (ScriptTool) -> Void

    var body: some View {
        Menu {
            Button("Beat Outline", systemImage: "list.bullet.indent") { open(.outline) }
            Toggle(isOn: $showsFlags) {
                Label("Flag Generic Lines", systemImage: "flag")
            }
            Button("Match My Style", systemImage: "person.text.rectangle") { open(.style) }
            Divider()
            Button("Version History", systemImage: "clock.arrow.circlepath") { open(.versions) }
        } label: {
            Image(systemName: "wand.and.stars")
                .frame(minWidth: Theme.Size.minTapTarget, minHeight: Theme.Size.minTapTarget)
        }
        .accessibilityLabel("Script tools")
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
                    .numericChange(Double(model.draft.totalWordCount))
                    .accessibilityLabel("\(model.draft.readTimeAccessibilityLabel), \(model.draft.totalWordCount) words")
                Text("Estimate based on about 150 words per minute.")
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
            }

            AdaptiveHStack(spacing: Theme.Space.sm) {
                SectionProgress(script: model.draft)
                Text("\(model.draft.completedSectionCount) of \(ScriptSection.allCases.count) complete")
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .numericChange(Double(model.draft.completedSectionCount))
                Spacer(minLength: 0)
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

#Preview("Just started") {
    NavigationStack {
        ScriptEditorView(
            script: .empty(id: "preview-new", title: "Desk tour", ideaId: nil),
            startsWriting: true,
            onSaved: { _ in }
        )
    }
    .environment(\.creatorAPI, MockCreatorAPI(latency: .zero))
    .preferredColorScheme(.dark)
}
