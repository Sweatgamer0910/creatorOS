//
//  ScriptEditorView.swift
//  CreatorOS
//
//  One script as one continuous page: the title, then each section as a
//  small heading and the creator's text, with wide margins and room
//  between lines. While they type, everything but the text steps back and
//  the keyboard bar carries what's needed: previous and next section,
//  Undo, Redo, Tools and Done. The count (with length and read time),
//  Teleprompter, Share and Tools sit in the navigation bar. Saving is
//  quiet unless something needs attention. A finished script ends with
//  its video's next step.
//
//  Kept from the card editor: autosave, version history, focus mode, the
//  Tools menu (beat outline, generic-line flags, Match My Style), "Tighten
//  this" on a selection, and the Writer's margin.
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
    @State private var nextStep: ScriptNextStepModel?

    var body: some View {
        Group {
            if let model, let writer, let tools, let nextStep {
                ScriptEditor(
                    model: model, writer: writer, tools: tools, nextStep: nextStep,
                    startsWriting: startsWriting, startSection: startSection
                )
            } else {
                Theme.Palette.background.ignoresSafeArea()
            }
        }
        .task {
            if model == nil {
                let editor = ScriptEditorModel(script: script, api: api, onSaved: onSaved)
                writer = WriterModel(editor: editor, api: api, engine: engine)
                tools = ScriptToolsModel(editor: editor)
                nextStep = ScriptNextStepModel(api: api)
                model = editor
            }
        }
    }
}

/// The camera, opened from the end of the page.
private struct FilmingTarget: Identifiable, Hashable {
    let roomID: VideoRoom.ID
    var id: VideoRoom.ID { roomID }
}

/// A room, opened at a part of it.
private struct RoomTarget: Hashable {
    let destination: StandupDestination
    let focus: RoomFocus?
}

private struct ScriptEditor: View {
    @Bindable var model: ScriptEditorModel
    @Bindable var writer: WriterModel
    @Bindable var tools: ScriptToolsModel
    let nextStep: ScriptNextStepModel
    let startsWriting: Bool
    let startSection: ScriptSection

    @State private var isShowingTeleprompter = false
    @State private var openTool: ScriptTool?
    @State private var quiet = ScriptPage.Quiet()
    @State private var notice: ScriptPage.SaveNotice?
    @State private var filming: FilmingTarget?
    @State private var room: RoomTarget?
    @FocusState private var field: PageField?
    @AppStorage(ScriptPage.TextStyle.storageKey) private var textStyle: ScriptPage.TextStyle = .serif
    @Environment(\.localStore) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    private var isQuiet: Bool { quiet.isQuiet }
    private var quietOpacity: Double {
        isQuiet ? Theme.Page.quietOpacity(reduceTransparency: reduceTransparency) : 1
    }
    private var takeLibrary: TakeLibrary { .library(for: store?.owner ?? .device) }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                page
                    .frame(maxWidth: Theme.Page.readableWidth, alignment: .leading)
                    .padding(.horizontal, Theme.Page.margin)
                    .padding(.vertical, Theme.Space.lg)
                    .frame(maxWidth: .infinity)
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
        .overlay(alignment: .top) { saveNotice }
        // While typing, the bar steps back too: no title.
        .scrollingNavigationTitle(isQuiet ? "" : "Script", title: isQuiet ? "" : model.draft.title)
        .navigationBarTitleDisplayMode(.inline)
        // A page to write on: no tab bar under the keyboard bar (it would
        // show through with a hardware keyboard).
        .toolbar(.hidden, for: .tabBar)
        .toolbar { toolbar }
        .modifier(EditorSheets(model: model, writer: writer, tools: tools, openTool: $openTool))
        .fullScreenCover(isPresented: $isShowingTeleprompter) {
            TeleprompterView(script: model.draft)
        }
        .fullScreenCover(item: $filming, onDismiss: { Task { await nextStep.load() } }) { target in
            FilmingView(roomID: target.roomID, script: model.draft, library: takeLibrary)
        }
        .tabDestination(item: $room) { RoomScreen(destination: $0.destination, focus: $0.focus) }
        .alert("Something went wrong", isPresented: isShowingStepError, presenting: nextStep.errorMessage) { _ in
            Button("OK", role: .cancel) {}
        } message: { Text($0) }
        .task {
            if startsWriting { field = .section(startSection) }
            await nextStep.load()
        }
        .onChange(of: model.draft) { model.draftChanged() }
        .onChange(of: model.saveState) { _, state in
            updateNotice(for: state)
        }
        .onChange(of: field) { _, now in
            if now == nil { setQuiet(.keyboardDismissed) }
        }
        .onChange(of: openTool) { if openTool != nil { setQuiet(.toolOpened) } }
        .onChange(of: tools.showsFlags) { setQuiet(.toolOpened) }
        .onChange(of: writer.isBusy) { if writer.isBusy { setQuiet(.toolOpened) } }
        .onDisappear {
            // Leaving mid-countdown still saves.
            Task { await model.saveNow() }
        }
        .animation(Theme.Motion.standard(reduceMotion: reduceMotion), value: writer.proposals.count)
        .animation(Theme.Motion.standard(reduceMotion: reduceMotion), value: writer.isBusy)
        .animation(Theme.Motion.standard(reduceMotion: reduceMotion), value: tools.showsFlags)
        .animation(Theme.Motion.standard(reduceMotion: reduceMotion), value: tools.ruleProposals)
        .animation(Theme.Motion.standard(reduceMotion: reduceMotion), value: tools.selection)
        .animation(Theme.Motion.standard(reduceMotion: reduceMotion), value: notice)
    }

    // MARK: The page

    private var page: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                TextField("Title", text: typed(\.title), axis: .vertical)
                    .font(textStyle.titleFont)
                    .foregroundStyle(Theme.Palette.text)
                    .focused($field, equals: .title)
                    .accessibilityLabel("Script title")
            }
            .scrollingTitleHeader()
            .padding(.bottom, Theme.Space.xl)

            if !writer.availability.isReady {
                // In place of the Writer's controls; the page itself works
                // exactly the same.
                TeamUnavailableView(availability: writer.availability, onRetry: writer.refreshAvailability)
                    .opacity(quietOpacity)
                    .padding(.bottom, Theme.Space.xl)
            }

            ForEach(ScriptSection.allCases) { section in
                sectionWithMargin(section)
                    .id(section)
                    .padding(.bottom, Theme.Page.sectionGap)
            }

            PageEnd(script: model.draft, nextStep: nextStep, takeLibrary: takeLibrary, onTake: take)
                .opacity(quietOpacity)
        }
        .animation(Theme.Motion.standard(reduceMotion: reduceMotion), value: isQuiet)
    }

    /// One section, with its tools and the Writer's margin under it unless
    /// it's collapsed.
    private func sectionWithMargin(_ section: ScriptSection) -> some View {
        let isCollapsed = model.focusedSection.map { $0 != section } ?? false
        return VStack(alignment: .leading, spacing: Theme.Space.sm) {
            ScriptPageSection(
                section: section,
                text: $model.draft[dynamicMember: section.text],
                isComplete: $model.draft[dynamicMember: section.isComplete],
                wordCount: model.draft.wordCount(of: section),
                isFocused: model.focusedSection == section,
                isCollapsed: isCollapsed,
                isQuiet: isQuiet,
                textStyle: textStyle,
                field: $field,
                onToggleFocus: { toggleFocus(on: section) },
                onSelectionChange: { text in
                    // A tap elsewhere clears the selection; the bar stays
                    // until it's used or closed, so its buttons can be tapped.
                    if let text {
                        tools.selection = .init(section: section, text: text)
                        setQuiet(.selected)
                    }
                },
                onTyped: { if !quiet.isQuiet { setQuiet(.typed) } }
            )
            if !isCollapsed {
                Group {
                    SectionToolsInline(section: section, tools: tools, writer: writer)
                    WriterMargin(section: section, script: model.draft, writer: writer)
                }
                .opacity(quietOpacity)
            }
        }
    }

    /// A binding to the creator's text that also notes they're typing.
    private func typed(_ keyPath: WritableKeyPath<Script, String>) -> Binding<String> {
        Binding(
            get: { model.draft[keyPath: keyPath] },
            set: { newValue in
                guard newValue != model.draft[keyPath: keyPath] else { return }
                model.draft[keyPath: keyPath] = newValue
                if !quiet.isQuiet { setQuiet(.typed) }
            }
        )
    }

    // MARK: Toolbars

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        if model.focusedSection != nil, !isQuiet {
            ToolbarItem(placement: .topBarLeading) {
                Button("Show All") { toggleFocus(on: nil) }
            }
        }
        if !isQuiet {
            ToolbarItem(placement: .topBarTrailing) {
                WordCountMenu(script: model.draft)
            }
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button("Teleprompter", systemImage: "play.rectangle") { isShowingTeleprompter = true }
                    .disabled(model.draft.readableSections.isEmpty)
                ScriptShareMenu(script: model.draft)
            }
            ToolbarItem(placement: .topBarTrailing) {
                ScriptToolsMenu(showsFlags: $tools.showsFlags, textStyle: $textStyle, open: { openTool = $0 })
            }
        }
        ToolbarItemGroup(placement: .keyboard) {
            KeyboardBar(
                field: $field,
                showsFlags: $tools.showsFlags,
                textStyle: $textStyle,
                onMove: move(to:),
                onOpen: { openTool = $0 }
            )
        }
    }

    // MARK: Save status

    @ViewBuilder
    private var saveNotice: some View {
        if let notice {
            SaveNoticeView(notice: notice) { Task { await model.saveNow() } }
                .padding(.top, Theme.Space.sm)
                .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
                .task(id: notice) {
                    // "Saved" is a moment, not a state.
                    guard notice == .saved else { return }
                    try? await Task.sleep(for: Theme.Motion.doneHold)
                    if self.notice == .saved { self.notice = nil }
                }
        }
    }

    private func updateNotice(for state: ScriptEditorModel.SaveState) {
        let next = ScriptPage.notice(after: state, showing: notice, isTyping: isQuiet)
        guard next != notice else { return }
        notice = next
        if let next, next.isProblem {
            AccessibilityNotification.Announcement(SaveNoticeView.text(for: next)).post()
        }
    }

    // MARK: Actions

    private func setQuiet(_ event: ScriptPage.Quiet.Event) {
        var next = quiet
        next.handle(event)
        guard next != quiet else { return }
        quiet = next
    }

    /// Previous or next section from the keyboard bar. In focus mode the
    /// focus moves with the cursor.
    private func move(to target: PageField) {
        if case .section(let section) = target, model.focusedSection != nil {
            withAnimation(Theme.Motion.standard(reduceMotion: reduceMotion)) { model.focus(on: section) }
        }
        field = target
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

    private func take(_ step: NextStep, on video: NextStep.Video) {
        Task {
            switch await nextStep.take(step, on: video) {
            case .room(let destination, let focus): room = RoomTarget(destination: destination, focus: focus)
            case .filming(let roomID, _): filming = FilmingTarget(roomID: roomID)
            case .moved, nil: break
            }
        }
    }

    private var isShowingStepError: Binding<Bool> {
        Binding(get: { nextStep.errorMessage != nil }, set: { if !$0 { nextStep.errorMessage = nil } })
    }
}

// MARK: - Sheets and alerts

/// The Tools menu's sheets, and the tools' and the Writer's alerts.
private struct EditorSheets: ViewModifier {
    let model: ScriptEditorModel
    @Bindable var writer: WriterModel
    @Bindable var tools: ScriptToolsModel
    @Binding var openTool: ScriptTool?

    func body(content: Content) -> some View {
        content
            .sheet(item: $openTool) { tool in
                switch tool {
                case .outline: BeatOutlineSheet(editor: model)
                case .style: MatchStyleSheet(tools: tools, writer: writer)
                case .versions: VersionHistorySheet(editor: model)
                }
            }
            .alert("Script tools", isPresented: isShowingToolsMessage, presenting: tools.message) { _ in
                Button("OK", role: .cancel) {}
            } message: { Text($0) }
            .alert("The Writer couldn't do that", isPresented: isShowingWriterError, presenting: writer.errorMessage) { _ in
                Button("OK", role: .cancel) {}
            } message: { Text($0) }
    }

    private var isShowingToolsMessage: Binding<Bool> {
        Binding(get: { tools.message != nil }, set: { if !$0 { tools.message = nil } })
    }

    private var isShowingWriterError: Binding<Bool> {
        Binding(get: { writer.errorMessage != nil }, set: { if !$0 { writer.errorMessage = nil } })
    }
}

// MARK: - The end of the page

/// When every written section is complete: one amber button, the video's
/// next step. Otherwise the page just ends.
private struct PageEnd: View {
    let script: Script
    let nextStep: ScriptNextStepModel
    let takeLibrary: TakeLibrary
    let onTake: (NextStep, NextStep.Video) -> Void

    var body: some View {
        if ScriptLibrary.isReady(script), let video = nextStep.video(for: script),
           let step = ScriptPage.nextStep(
               for: script, video: video,
               takeCount: video.room.map { takeLibrary.takes(for: $0.id).count } ?? 0
           ) {
            VStack(alignment: .leading, spacing: Theme.Space.md) {
                Text("Every written section is complete.")
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
                Button {
                    onTake(step, video)
                } label: {
                    Label(step.title, systemImage: step.systemImage)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.creatorPrimary)
                .disabled(nextStep.isTakingStep)
                .accessibilityHint(step.hint)
            }
            .transition(.opacity)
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

#Preview("Finished: next step") {
    // Every written section complete: the page ends with the video's step.
    var finished = SampleData.scripts[0]
    for section in ScriptSection.allCases { finished[keyPath: section.isComplete] = true }
    return NavigationStack {
        ScriptEditorView(script: finished, onSaved: { _ in })
    }
    .environment(\.creatorAPI, MockCreatorAPI(latency: .zero))
    .preferredColorScheme(.dark)
}

#Preview("AX5") {
    NavigationStack {
        ScriptEditorView(script: SampleData.scripts[0], onSaved: { _ in })
    }
    .environment(\.creatorAPI, MockCreatorAPI(latency: .zero))
    .dynamicTypeSize(.accessibility5)
    .preferredColorScheme(.dark)
}
