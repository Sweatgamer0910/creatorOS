//
//  ScriptStudioView.swift
//  CreatorOS
//
//  The native Script Studio list, in the Scripts tab. The + button starts
//  a script from an idea or a blank one (NewScriptMenu.swift).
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
    @Environment(\.creatorAPI) private var api
    @State private var isPickingIdea = false
    @Environment(\.tabContext) private var tabContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var zoom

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
                content
            }
            // A second tap on the Scripts tab: back to the first script.
            // (A List scrolls to a row by its data id.)
            .onChange(of: tabContext.map { $0.router.scrollRequest(for: $0.tab) } ?? 0) {
                guard let first = model.scripts.first else { return }
                withAnimation(reduceMotion ? nil : Theme.Motion.premiumOut) {
                    proxy.scrollTo(first.id, anchor: .top)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.Palette.background)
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
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NewScriptMenu(
                    isStarting: model.isStarting,
                    onFromIdea: { isPickingIdea = true },
                    onBlank: startBlank
                )
            }
        }
        .sheet(isPresented: $isPickingIdea) {
            IdeaPickerSheet(
                ideas: model.ideasWithoutScript,
                onPick: { idea in Task { await model.startScript(for: idea) } },
                onBlank: startBlank
            )
        }
        .alert("Couldn't start the script", isPresented: isShowingError, presenting: model.errorMessage) { _ in
            Button("OK", role: .cancel) {}
        } message: { message in
            Text(message)
        }
    }

    private func startBlank() {
        Task { await model.startBlankScript() }
    }

    private var isShowingError: Binding<Bool> {
        Binding(get: { model.errorMessage != nil }, set: { if !$0 { model.errorMessage = nil } })
    }

    @ViewBuilder
    private var content: some View {
        switch model.phase {
        case .loading:
            SkeletonRows(SkeletonData.scripts) { ScriptRow(script: $0) }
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
                action: { isPickingIdea = true }
            )
            .listRowBackground(Color.clear)
        case .loaded:
            Section {
                ForEach(model.scripts) { script in
                    NavigationLink(value: ScriptRoute(id: script.id)) {
                        ScriptRow(script: script)
                    }
                    .zoomSource(id: ScriptRoute(id: script.id), in: zoom)
                    .swipeActions(edge: .leading) {
                        if let room = model.room(for: script) {
                            NavigationLink(value: StandupDestination.room(id: room.id, title: room.title)) {
                                Label("Room", systemImage: "door.left.hand.open")
                            }
                            .tint(Theme.Palette.surfaceRaised)
                        }
                    }
                    .contextMenu {
                        if let room = model.room(for: script) {
                            NavigationLink(value: StandupDestination.room(id: room.id, title: room.title)) {
                                Label("Open Room", systemImage: "door.left.hand.open")
                            }
                        }
                    }
                }
            } footer: {
                if isDeviceOnly(api) {
                    Text("Saved on this iPhone. Sign in to edit your real scripts.")
                }
            }
        }
    }

}

/// Title, section progress and the read-time estimate.
struct ScriptRow: View {
    let script: Script
    @Environment(\.localStore) private var store

    private var isPending: Bool { store?.isPending(.script, id: script.id) == true }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            Text(script.title)
                .font(Theme.Font.bodyLarge)
                .foregroundStyle(Theme.Palette.text)

            HStack(spacing: Theme.Space.sm) {
                SectionProgress(script: script)
                Text("\(script.completedSectionCount)/\(ScriptSection.allCases.count)")
                    .font(Theme.Font.mono)
                    .foregroundStyle(Theme.Palette.textMuted)
                Text("·")
                    .foregroundStyle(Theme.Palette.textMuted)
                Text(script.readTimeLabel)
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
            }
            if isPending {
                WaitingToSyncLabel()
            }
        }
        .padding(.vertical, Theme.Space.xs)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            "\(script.title). \(script.completedSectionCount) of \(ScriptSection.allCases.count) sections complete. \(script.readTimeAccessibilityLabel).\(isPending ? " Waiting to sync." : "")"
        )
    }
}

/// Four small bars, one per section, filled teal when complete.
struct SectionProgress: View {
    let script: Script

    var body: some View {
        HStack(spacing: Theme.Space.xs) {
            ForEach(ScriptSection.allCases) { section in
                Capsule()
                    .fill(script[keyPath: section.isComplete] ? Theme.Palette.teal : Theme.Palette.border)
                    .frame(width: Theme.Space.md, height: Theme.Space.xs)
            }
        }
        .accessibilityHidden(true)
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
