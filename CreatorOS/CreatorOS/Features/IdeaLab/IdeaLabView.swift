//
//  IdeaLabView.swift
//  CreatorOS
//
//  The native Idea Lab: capture an idea in one line, browse, edit and
//  delete. The Ideas tab.
//

import SwiftUI

struct IdeaLabView: View {
    @Environment(\.creatorAPI) private var api
    @Environment(\.teamEngine) private var engine
    @State private var model: IdeaLabModel?

    var body: some View {
        Group {
            if let model {
                IdeaList(model: model)
            } else {
                Theme.Palette.background.ignoresSafeArea()
            }
        }
        .task {
            // Created here, not in init, because the API comes from the
            // environment and init would rebuild the model on every render.
            if model == nil {
                model = IdeaLabModel(api: api, engine: engine)
            }
        }
    }
}

private struct IdeaList: View {
    @Bindable var model: IdeaLabModel
    @Environment(\.creatorAPI) private var api

    @State private var editing: Idea?
    @State private var researching: Idea?
    @State private var pendingDelete: Idea?
    @Namespace private var zoom
    @FocusState private var isCaptureFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        List {
            Section {
                QuickCaptureField(
                    text: $model.draftTitle,
                    isSaving: model.isCapturing,
                    isFocused: $isCaptureFocused,
                    onSubmit: capture
                )
                .tabScrollTop()
            }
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
        .onChange(of: IdeaImporter.shared.importCount) {
            // Ideas arrived from the share sheet; show them.
            Task { await model.load() }
        }
        .animation(reduceMotion ? nil : Theme.Motion.snappy, value: model.ideas)
        .tabDestination(item: $researching) { idea in
            RoomResearchView(idea: idea)
                .zoomDestination(id: idea.id, in: zoom)
        }
        .tabDestination(item: $model.openedScript) { opened in
            ScriptEditorView(script: opened.script, startsWriting: opened.isNew, onSaved: { _ in })
        }
        .sheet(item: $editing) { idea in
            IdeaEditorSheet(
                idea: idea,
                series: model.series,
                nextEpisode: { model.nextEpisode(in: $0, excluding: idea.id) },
                onSave: { try await model.save($0) }
            )
        }
        .alert("Something went wrong", isPresented: isShowingError, presenting: model.errorMessage) { _ in
            Button("OK", role: .cancel) {}
        } message: { message in
            Text(message)
        }
    }

    @ViewBuilder
    private var content: some View {
        switch model.phase {
        case .loading:
            // One row holding the outline, so VoiceOver hears "Loading"
            // once rather than once per placeholder.
            SkeletonRows(SkeletonData.ideas) { IdeaRow(idea: $0, seriesLabel: nil) }
                .skeleton(cachedIn: .idea)
        case .failed(let message):
            EmptyStateView(
                systemImage: "wifi.exclamationmark",
                title: "Couldn't load your ideas",
                message: message,
                actionTitle: "Try Again",
                action: { Task { await model.load() } }
            )
            .listRowBackground(Color.clear)
        case .loaded where model.ideas.isEmpty:
            EmptyStateView(
                systemImage: "lightbulb",
                title: "Your next video starts here",
                message: "Type an idea above and press Return to save it. Tap an idea to add notes or put it in a series. Swipe right to open its video room, and left to delete."
            )
            .listRowBackground(Color.clear)
        case .loaded:
            ideaSection
        }
    }

    private var ideaSection: some View {
        Section {
            ForEach(model.ideas) { idea in
                Button {
                    editing = idea
                } label: {
                    IdeaRow(idea: idea, seriesLabel: model.seriesLabel(for: idea))
                }
                .zoomSource(id: idea.id, in: zoom)
                .swipeActions(edge: .leading) {
                    Button {
                        researching = idea
                    } label: {
                        Label("Room", systemImage: "door.left.hand.open")
                    }
                    .tint(Theme.Palette.Team.researcher)
                }
                .contextMenu {
                    Button("Open Video Room", systemImage: "door.left.hand.open") { researching = idea }
                    Button("Edit Idea", systemImage: "pencil") { editing = idea }
                    if model.script(for: idea) != nil {
                        Button("Open Script", systemImage: "doc.text") { model.openScript(for: idea) }
                    } else {
                        Button("Start Script", systemImage: "doc.badge.plus") {
                            Task { await model.startScript(for: idea) }
                        }
                    }
                    if model.needsCard(idea) {
                        Button("Add to Pipeline", systemImage: "rectangle.stack.badge.plus") {
                            Task { await model.addToPipeline(idea) }
                        }
                    }
                }
                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                    // No destructive role: that would animate the row away
                    // before the user has confirmed.
                    Button {
                        pendingDelete = idea
                    } label: {
                        Label("Delete", systemImage: "trash")
                    }
                    .tint(Theme.Palette.danger)
                }
                // On the row whose swipe asked, so it points at that idea.
                .confirmationDialog("Delete this idea?", isPresented: isConfirmingDelete(of: idea), titleVisibility: .visible) {
                    Button("Delete Idea", role: .destructive) {
                        Task { await model.delete(idea) }
                    }
                } message: {
                    Text("“\(idea.title)” will be removed. This can't be undone.")
                }
            }
        } footer: {
            if isDeviceOnly(api) {
                Text("Saved on this iPhone. Sign in to upload your ideas to your account.")
            }
        }
    }

    private func capture() {
        Task {
            if await model.capture() {
                // Keep the keyboard up for the next idea.
                isCaptureFocused = true
            }
        }
    }

    private func isConfirmingDelete(of idea: Idea) -> Binding<Bool> {
        Binding(
            get: { pendingDelete?.id == idea.id },
            set: { if !$0 { pendingDelete = nil } }
        )
    }

    private var isShowingError: Binding<Bool> {
        Binding(
            get: { model.errorMessage != nil },
            set: { if !$0 { model.errorMessage = nil } }
        )
    }
}

#Preview("Ideas") {
    NavigationStack {
        IdeaLabView()
            .navigationTitle("Ideas")
            .navigationBarTitleDisplayMode(.large)
    }
    .environment(\.creatorAPI, MockCreatorAPI(latency: .zero))
    .preferredColorScheme(.dark)
}

#Preview("Empty") {
    NavigationStack {
        IdeaLabView()
            .navigationTitle("Ideas")
            .navigationBarTitleDisplayMode(.large)
    }
    .environment(\.creatorAPI, MockCreatorAPI(latency: .zero, ideas: []))
    .preferredColorScheme(.dark)
}
