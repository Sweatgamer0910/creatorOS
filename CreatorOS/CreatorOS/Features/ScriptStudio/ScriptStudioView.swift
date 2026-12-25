//
//  ScriptStudioView.swift
//  CreatorOS
//
//  The Scripts tab as a library: Writing, Ready and Filmed (empty groups
//  hidden), searchable across titles and all four sections, sorted from a
//  toolbar menu (remembered). Rows swipe or long-press for Open Room,
//  Teleprompter, Share, Duplicate and Delete. The + button starts a script
//  from an idea or a blank one (NewScriptMenu.swift).
//

import SwiftUI

/// Pushes the editor for one script.
struct ScriptRoute: Hashable {
    let id: Script.ID
}

struct ScriptStudioView: View {
    @Environment(\.creatorAPI) private var api
    @State private var model: ScriptStudioModel?

    var body: some View {
        Group {
            if let model {
                ScriptList(model: model)
            } else {
                Theme.Palette.background.ignoresSafeArea()
            }
        }
        .task {
            // Created here because the API comes from the environment.
            if model == nil {
                model = ScriptStudioModel(api: api)
            }
        }
    }
}

private struct ScriptList: View {
    @Bindable var model: ScriptStudioModel
    @State private var isPickingIdea = false
    @State private var query = ""
    @State private var prompting: Script?
    @State private var sharing: Script?
    @AppStorage("scripts.sort") private var sort: ScriptLibrary.Sort = .lastEdited
    @Environment(\.tabContext) private var tabContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var zoom

    private var sections: [ScriptLibrary.Section] {
        model.library.sections(sortedBy: sort, matching: query)
    }

    var body: some View {
        ScrollViewReader { proxy in
            List {
                if let refreshError = model.refreshError {
                    InlineErrorBanner(message: refreshError) {
                        Task { await model.load() }
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }
                ScriptLibraryContent(
                    model: model, sections: sections, query: query, zoom: zoom,
                    handlers: handlers, onStart: { isPickingIdea = true }
                )
            }
            // A second tap on the Scripts tab: back to the first script.
            // (A List scrolls to a row by its data id.)
            .onChange(of: tabContext.map { $0.router.scrollRequest(for: $0.tab) } ?? 0) {
                guard let first = sections.first?.items.first else { return }
                withAnimation(reduceMotion ? nil : Theme.Motion.premiumOut) {
                    proxy.scrollTo(first.id, anchor: .top)
                }
            }
        }
        // A deleted or duplicated script slides out or in.
        .animation(Theme.Motion.standard(reduceMotion: reduceMotion), value: model.scripts.map(\.id))
        .scrollContentBackground(.hidden)
        .background(Theme.Palette.background)
        .searchable(text: $query, prompt: "Titles and script text")
        .syncRefreshable { await model.load() }
        .task { await model.loadIfNeeded() }
        .navigationDestination(for: StandupDestination.self) { RoomScreen(destination: $0) }
        .navigationDestination(for: ScriptRoute.self) { route in
            if let script = model.script(id: route.id) {
                ScriptEditorView(script: script, onSaved: model.didSave)
                    .zoomDestination(id: route, in: zoom)
            }
        }
        .tabDestination(item: $model.started) { script in
            ScriptEditorView(script: script, startsWriting: true, onSaved: model.didSave)
        }
        .toolbar { toolbar }
        .sheet(isPresented: $isPickingIdea) {
            IdeaPickerSheet(
                ideas: model.ideasWithoutScript,
                onPick: { idea in Task { await model.startScript(for: idea) } },
                onBlank: startBlank
            )
        }
        .sheet(item: $sharing) { ScriptShareSheet(script: $0) }
        .fullScreenCover(item: $prompting) { TeleprompterView(script: $0) }
        .alert(model.errorTitle, isPresented: isShowingError, presenting: model.errorMessage) { _ in
            Button("OK", role: .cancel) {}
        } message: { message in
            Text(message)
        }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Menu {
                Picker("Sort By", selection: $sort.animation(Theme.Motion.standard(reduceMotion: reduceMotion))) {
                    ForEach(ScriptLibrary.Sort.allCases) { Text($0.label).tag($0) }
                }
            } label: {
                Label("Sort", systemImage: "arrow.up.arrow.down")
            }
            .accessibilityLabel("Sort scripts")
            .accessibilityValue(sort.label)
        }
        ToolbarItem(placement: .topBarTrailing) {
            NewScriptMenu(
                isStarting: model.isStarting,
                onFromIdea: { isPickingIdea = true },
                onBlank: startBlank
            )
        }
    }

    private var handlers: ScriptActionHandlers {
        ScriptActionHandlers(
            onTeleprompter: { prompting = $0 },
            onShare: { sharing = $0 },
            onDuplicate: { script in Task { await model.duplicate(script) } },
            onDelete: { script in Task { await model.delete(script) } }
        )
    }

    private func startBlank() {
        Task { await model.startBlankScript() }
    }

    private var isShowingError: Binding<Bool> {
        Binding(get: { model.errorMessage != nil }, set: { if !$0 { model.errorMessage = nil } })
    }
}

/// The list's rows for each phase: a skeleton, an error, an empty library,
/// no search results, or the groups.
private struct ScriptLibraryContent: View {
    let model: ScriptStudioModel
    let sections: [ScriptLibrary.Section]
    let query: String
    let zoom: Namespace.ID
    let handlers: ScriptActionHandlers
    let onStart: () -> Void
    @Environment(\.creatorAPI) private var api

    var body: some View {
        switch model.phase {
        case .loading:
            SkeletonRows(SkeletonData.scripts) { ScriptLibraryRow(item: ScriptLibrary.Item(script: $0, card: nil, group: .writing)) }
                .skeleton(cachedIn: .script)
        case .failed(let message):
            EmptyStateView(
                systemImage: "wifi.exclamationmark",
                title: "Couldn't load your scripts",
                message: message,
                actionTitle: "Try Again",
                action: { Task { await model.load() } }
            )
            .listRowBackground(Color.clear)
        case .loaded where model.scripts.isEmpty:
            EmptyStateView(
                systemImage: "doc.text",
                title: "No scripts yet",
                message: "Scripts are written in four parts: hook, intro, body and outro. Start one from an idea, or a blank one, and read it from the teleprompter when it's ready.",
                actionTitle: "Start a Script",
                action: onStart
            )
            .listRowBackground(Color.clear)
        case .loaded where sections.isEmpty:
            ContentUnavailableView.search(text: query)
                .listRowBackground(Color.clear)
        case .loaded:
            ForEach(sections) { section in
                Section {
                    ForEach(section.items) { item in
                        row(item)
                            .studioListRow()
                    }
                } header: {
                    SectionHeader(section.group.title)
                        .textCase(nil)
                } footer: {
                    if section.id == sections.last?.id, isDeviceOnly(api) {
                        Text("Saved on this iPhone. Sign in to edit your real scripts.")
                    }
                }
            }
        }
    }

    private func row(_ item: ScriptLibrary.Item) -> some View {
        NavigationLink(value: ScriptRoute(id: item.id)) {
            ScriptLibraryRow(item: item, match: model.library.match(for: item.id, query: query), query: query)
        }
        .zoomSource(id: ScriptRoute(id: item.id), in: zoom)
        .scriptActions(item.script, room: model.room(for: item.script), handlers: handlers)
        .disabled(model.workingOn == item.id)
    }
}

#Preview("Scripts") {
    NavigationStack {
        ScriptStudioView()
            .navigationTitle("Scripts")
            .navigationBarTitleDisplayMode(.large)
    }
    .environment(\.creatorAPI, MockCreatorAPI(latency: .zero))
    .preferredColorScheme(.dark)
}

#Preview("Empty") {
    NavigationStack {
        ScriptStudioView()
            .navigationTitle("Scripts")
    }
    .environment(\.creatorAPI, MockCreatorAPI(latency: .zero, scripts: []))
    .preferredColorScheme(.dark)
}

#Preview("AX5") {
    NavigationStack {
        ScriptStudioView()
            .navigationTitle("Scripts")
            .navigationBarTitleDisplayMode(.large)
    }
    .environment(\.creatorAPI, MockCreatorAPI(latency: .zero))
    .dynamicTypeSize(.accessibility5)
    .preferredColorScheme(.dark)
}
