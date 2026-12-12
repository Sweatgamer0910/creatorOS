//
//  ScriptStudioView.swift
//  CreatorOS
//
//  The native Script Studio list. Shown in the Scripts tab when Settings >
//  Labs > Native Script Studio is on; otherwise the tab shows /scripts.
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

    var body: some View {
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
        .scrollContentBackground(.hidden)
        .background(Theme.Palette.background)
        .syncRefreshable { await model.load() }
        .task { await model.loadIfNeeded() }
        .navigationDestination(for: StandupDestination.self) { RoomScreen(destination: $0) }
        .navigationDestination(for: ScriptRoute.self) { route in
            if let script = model.script(id: route.id) {
                ScriptEditorView(script: script, onSaved: model.didSave)
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch model.phase {
        case .loading:
            ProgressView()
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
                .accessibilityLabel("Loading scripts")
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
                message: "Scripts are written in four parts: hook, intro, body and outro. Start one from an idea in CreatorOS on the web and it shows up here, ready to edit and read from the teleprompter."
            )
            .listRowBackground(Color.clear)
        case .loaded:
            Section {
                ForEach(model.scripts) { script in
                    NavigationLink(value: ScriptRoute(id: script.id)) {
                        ScriptRow(script: script)
                    }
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
            .navigationBarTitleDisplayMode(.inline)
    }
    .environment(\.creatorAPI, MockCreatorAPI(latency: .zero))
    .preferredColorScheme(.dark)
}
