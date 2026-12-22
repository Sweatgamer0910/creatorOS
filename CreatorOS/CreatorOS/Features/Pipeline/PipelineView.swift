//
//  PipelineView.swift
//  CreatorOS
//
//  The native Pipeline: the five stages as columns, paged sideways, with
//  the next column peeking in so a card can be dropped on it. Drag a card
//  to move it (a tap of haptics on pick-up and on drop), or use its
//  "Move to…" menu.
//

import SwiftUI
import UniformTypeIdentifiers

/// Where a pipeline card leads.
enum PipelineRoute: Hashable {
    case script(Script.ID)
    case room(StandupDestination)
}

struct PipelineView: View {
    @Environment(\.creatorAPI) private var api
    @State private var model: PipelineModel?

    var body: some View {
        Group {
            if let model {
                PipelineBoard(model: model)
            } else {
                Theme.Palette.background.ignoresSafeArea()
            }
        }
        .task {
            // Created here because the API comes from the environment.
            if model == nil {
                model = PipelineModel(api: api)
            }
        }
    }
}

private struct PipelineBoard: View {
    @Bindable var model: PipelineModel
    @State private var editingIdea: Idea?
    @State private var editingDate: DueDateTarget?

    var body: some View {
        content
            .background(Theme.Palette.background)
            .task { await model.loadIfNeeded() }
            // A sync or another screen moved a card: show it.
            .reloadsOnStoreChange { await model.load() }
            .sensoryFeedback(.selection, trigger: model.moveCount)
            .navigationDestination(for: PipelineRoute.self) { route in
                switch route {
                case .script(let id):
                    if let script = model.script(id: id) {
                        ScriptEditorView(script: script, onSaved: model.didSave)
                    }
                case .room(let destination):
                    RoomScreen(destination: destination)
                }
            }
            .sheet(item: $editingIdea) { idea in
                IdeaEditorSheet(
                    idea: idea,
                    series: model.series,
                    nextEpisode: { model.nextEpisode(in: $0, excluding: idea.id) },
                    onSave: { try await model.save($0) }
                )
            }
            .dueDateSheet(item: $editingDate) { _ in
                // The store change reloads the board; the mock needs a nudge.
                Task { await model.load() }
            }
            .alert("Couldn't move it", isPresented: isShowingError, presenting: model.errorMessage) { _ in
                Button("OK", role: .cancel) {}
            } message: { Text($0) }
    }

    @ViewBuilder
    private var content: some View {
        switch model.phase {
        case .loading:
            ProgressView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityLabel("Loading your pipeline")
        case .failed(let message):
            EmptyStateView(
                systemImage: "wifi.exclamationmark",
                title: "Couldn't load the Pipeline",
                message: message,
                actionTitle: "Try Again",
                action: { Task { await model.load() } }
            )
            .frame(maxHeight: .infinity)
        case .loaded where model.items.isEmpty:
            EmptyStateView(
                systemImage: "rectangle.split.3x1",
                title: "No videos in the Pipeline yet",
                message: "Every video moves from Idea to Scripted, Filming, Editing and Published. Save an idea in Idea Lab and it starts here."
            )
            .frame(maxHeight: .infinity)
        case .loaded:
            GeometryReader { proxy in
                ScrollView(.horizontal) {
                    HStack(alignment: .top, spacing: Theme.Space.md) {
                        ForEach(PipelineStatus.allCases) { status in
                            PipelineColumn(
                                status: status, model: model,
                                onEditIdea: { editingIdea = $0 },
                                onEditDate: { editingDate = DueDateTarget($0) }
                            )
                                // One column per page, with the next one
                                // peeking in as a drop target.
                                .frame(
                                    width: proxy.size.width - Theme.Space.xxxl - Theme.Space.base,
                                    height: proxy.size.height
                                )
                        }
                    }
                    .scrollTargetLayout()
                    // A second tap on the tab pages back to Idea.
                    .tabScrollTop()
                }
                .scrollTargetBehavior(.viewAligned)
                .contentMargins(.horizontal, Theme.Space.base, for: .scrollContent)
                .scrollIndicators(.hidden)
            }
        }
    }

    private var isShowingError: Binding<Bool> {
        Binding(get: { model.errorMessage != nil }, set: { if !$0 { model.errorMessage = nil } })
    }
}

// MARK: - Column

private struct PipelineColumn: View {
    let status: PipelineStatus
    let model: PipelineModel
    let onEditIdea: (Idea) -> Void
    let onEditDate: (ContentItem) -> Void

    @State private var isTargeted = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    private var columnFill: Color {
        reduceTransparency ? Theme.Palette.surface : Theme.Palette.surface.opacity(Theme.Tint.columnFill)
    }

    private var items: [ContentItem] { model.items(in: status) }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            HStack {
                StageChip(status: status)
                Spacer()
                Text(items.count.formatted())
                    .font(Theme.Font.mono)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .accessibilityLabel("\(items.count) \(items.count == 1 ? "video" : "videos")")
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)

            ScrollView {
                LazyVStack(spacing: Theme.Space.md) {
                    ForEach(items) { item in
                        PipelineCard(item: item, model: model, onEditIdea: onEditIdea, onEditDate: onEditDate)
                    }
                    if items.isEmpty {
                        Text("Drag a video here, or use a card's Move to… menu.")
                            .font(Theme.Font.caption)
                            .foregroundStyle(Theme.Palette.textMuted)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity, minHeight: Theme.Size.minTapTarget * 2)
                    }
                }
                .padding(.bottom, Theme.Space.xl)
            }
            .scrollIndicators(.hidden)
        }
        .padding(Theme.Space.md)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(
            RoundedRectangle(cornerRadius: Theme.Radius.xl)
                .fill(isTargeted ? Theme.Palette.surfaceRaised : columnFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.xl)
                .strokeBorder(isTargeted ? Theme.Palette.accent : Theme.Palette.border)
        )
        .animation(reduceMotion ? nil : Theme.Motion.snappy, value: isTargeted)
        .dropDestination(for: String.self) { ids, _ in
            guard let id = ids.first, model.item(id: id) != nil else { return false }
            Task { await model.move(id, to: status) }
            return true
        } isTargeted: { isTargeted = $0 }
        .padding(.vertical, Theme.Space.sm)
    }
}
