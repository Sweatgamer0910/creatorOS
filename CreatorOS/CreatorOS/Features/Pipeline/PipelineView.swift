//
//  PipelineView.swift
//  CreatorOS
//
//  The Pipeline: where every video is. A stage bar on top shows all five
//  stages with their counts. Under it, one of two layouts, chosen from
//  the toolbar and remembered:
//  - Board: the stages as columns, paged sideways, with the next column
//    peeking in. The bar follows the page, and tapping a stage pages to
//    it. Drag a card to move it; holding it near an edge pages the board.
//  - Schedule: every video still to come by date (PipelineScheduleView).
//  A move can be undone for a few seconds. Both layouts pull to refresh.
//

import SwiftUI
import UniformTypeIdentifiers

/// Where a pipeline card leads.
enum PipelineRoute: Hashable {
    case script(Script.ID)
    case room(StandupDestination)

    /// What tapping the video does, for VoiceOver.
    var hint: String {
        switch self {
        case .script: "Opens its script"
        case .room: "Opens its room"
        }
    }
}

/// The two ways to see the Pipeline.
enum PipelineLayout: String, CaseIterable, Identifiable {
    case board, schedule

    var id: String { rawValue }

    var title: String {
        switch self {
        case .board: "Board"
        case .schedule: "Schedule"
        }
    }

    var systemImage: String {
        switch self {
        case .board: "rectangle.split.3x1"
        case .schedule: "calendar"
        }
    }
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
    @Namespace private var zoom
    @State private var editingIdea: Idea?
    @State private var editingDate: DueDateTarget?
    @State private var page: PipelineStatus? = .idea
    @AppStorage("pipeline.layout") private var layout: PipelineLayout = .board
    @Environment(\.localStore) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Takes belong to whoever is using the app, as on Home.
    private var takeLibrary: TakeLibrary { .library(for: store?.owner ?? .device) }

    var body: some View {
        content
            .background(Theme.Palette.background)
            .toolbar { layoutMenu }
            .studioBottomBar { undoBar }
            .animation(Theme.Motion.standard(reduceMotion: reduceMotion), value: model.recentMove)
            .task { await model.loadIfNeeded() }
            // A sync or another screen moved a card: show it.
            .reloadsOnStoreChange { await model.load() }
            .onDisappear { model.endUndo() }
            .sensoryFeedback(.selection, trigger: model.moveCount)
            .navigationDestination(for: PipelineRoute.self) { route in
                switch route {
                case .script(let id):
                    if let script = model.script(id: id) {
                        ScriptEditorView(script: script, onSaved: model.didSave)
                            .zoomDestination(id: route, in: zoom)
                    }
                case .room(let destination):
                    RoomScreen(destination: destination)
                        .zoomDestination(id: route, in: zoom)
                }
            }
            .zoomNamespace(zoom)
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
            .alert("Couldn't save that change", isPresented: isShowingError, presenting: model.errorMessage) { _ in
                Button("OK", role: .cancel) {}
            } message: { Text($0) }
    }

    @ViewBuilder
    private var content: some View {
        switch model.phase {
        case .loading:
            PipelineSkeleton()
                .skeleton(cachedIn: .contentItem)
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
                message: "Every video moves from Idea to Scripted, Filming, Editing and Published. Save an idea in Ideas and it starts here."
            )
            .frame(maxHeight: .infinity)
        case .loaded:
            VStack(spacing: Theme.Space.sm) {
                PipelineStageBar(
                    counts: model.counts,
                    current: layout == .board ? (page ?? .idea) : nil,
                    onSelect: show
                )
                switch layout {
                case .board:
                    BoardPages(
                        model: model, page: $page, takeCount: takeCount,
                        onEditIdea: { editingIdea = $0 },
                        onEditDate: { editingDate = DueDateTarget($0) }
                    )
                case .schedule:
                    PipelineScheduleView(
                        model: model, takeCount: takeCount,
                        onEditIdea: { editingIdea = $0 },
                        onEditDate: { editingDate = DueDateTarget($0) }
                    )
                }
            }
        }
    }

    private func takeCount(_ room: VideoRoom.ID) -> Int {
        takeLibrary.takes(for: room).count
    }

    /// A stage in the bar: page the board to it (from the Schedule, back
    /// to the Board first).
    private func show(_ stage: PipelineStatus) {
        layout = .board
        withAnimation(Theme.Motion.standard(reduceMotion: reduceMotion)) { page = stage }
    }

    private var layoutMenu: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Menu {
                Picker("Layout", selection: $layout) {
                    ForEach(PipelineLayout.allCases) { each in
                        Label(each.title, systemImage: each.systemImage).tag(each)
                    }
                }
            } label: {
                Label("Layout: \(layout.title)", systemImage: layout.systemImage)
            }
        }
    }

    /// "“Studio tour” moved to Editing. Undo", while it can be taken back.
    @ViewBuilder
    private var undoBar: some View {
        if let move = model.recentMove {
            UndoLine(text: move.message) {
                Task { await model.undoMove() }
            }
            .padding(.leading, Theme.Space.base)
            .padding(.trailing, Theme.Space.xs)
            .background(RoundedRectangle(cornerRadius: Theme.Radius.lg).fill(Theme.Palette.surfaceRaised))
            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.lg).strokeBorder(Theme.Palette.border, lineWidth: Theme.Stroke.hairline))
            .padding(.horizontal, Theme.Space.base)
            .padding(.vertical, Theme.Space.sm)
            .transition(.opacity)
        }
    }

    private var isShowingError: Binding<Bool> {
        Binding(get: { model.errorMessage != nil }, set: { if !$0 { model.errorMessage = nil } })
    }
}

// MARK: - Board

/// The stages as columns, one per page with the next peeking in. Holding
/// a dragged card near an edge (or over the peeking column) pages there.
private struct BoardPages: View {
    let model: PipelineModel
    @Binding var page: PipelineStatus?
    let takeCount: (VideoRoom.ID) -> Int
    let onEditIdea: (Idea) -> Void
    let onEditDate: (ContentItem) -> Void

    /// The column a dragged card is over, and where it's asking to page.
    @State private var hovered: PipelineStatus?
    @State private var edgeTarget: PipelineStatus?
    @State private var edgeTask: Task<Void, Never>?
    /// A page to settle on. iOS scrolls the board itself while a card is
    /// dragged near its edge, which can leave it between two pages; this
    /// snaps it back onto one.
    @State private var settle: Settle?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct Settle: Equatable {
        let stage: PipelineStatus
        let id = UUID()
    }

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width - Theme.Space.xxxl - Theme.Space.base
            ScrollViewReader { reader in
                ScrollView(.horizontal) {
                    HStack(alignment: .top, spacing: Theme.Space.md) {
                        // Identified by the stage itself (not its raw value),
                        // so the scroll position is the stage on screen.
                        ForEach(PipelineStatus.allCases, id: \.self) { status in
                            PipelineColumn(
                                status: status, model: model, takeCount: takeCount,
                                onEditIdea: onEditIdea, onEditDate: onEditDate,
                                onHover: { hover(over: status, at: $0, width: width) },
                                onDrop: { settle = Settle(stage: status) }
                            )
                            .frame(width: width, height: geometry.size.height)
                        }
                    }
                    .scrollTargetLayout()
                    // A second tap on the tab pages back to Idea.
                    .tabScrollTop()
                }
                .scrollPosition(id: $page, anchor: .leading)
                .scrollTargetBehavior(.viewAligned)
                .contentMargins(.horizontal, Theme.Space.base, for: .scrollContent)
                .scrollIndicators(.hidden)
                .onChange(of: settle) { _, request in
                    guard let request else { return }
                    // scrollTo always scrolls, even when `page` already
                    // names this stage and only the offset drifted.
                    withAnimation(Theme.Motion.standard(reduceMotion: reduceMotion)) {
                        reader.scrollTo(request.stage, anchor: .leading)
                        page = request.stage
                    }
                }
            }
        }
    }

    /// A dragged card moved over a column (or left it, with no location).
    private func hover(over column: PipelineStatus, at location: CGPoint?, width: CGFloat) {
        if let location {
            hovered = column
            schedulePage(to: PipelineSchedule.pageTarget(
                over: column, x: location.x, width: width,
                current: page ?? .idea, edge: Theme.Size.dragEdge
            ))
        } else if hovered == column {
            hovered = nil
            schedulePage(to: nil)
            settleIfDragEnded()
        }
    }

    /// Leaving one column for the next passes through "over nothing", so
    /// only settle once nothing has been hovered for a moment: the drag
    /// was cancelled or left the board.
    private func settleIfDragEnded() {
        Task {
            try? await Task.sleep(for: Theme.Motion.dragEdgeDwell)
            guard hovered == nil else { return }
            settle = Settle(stage: page ?? .idea)
        }
    }

    /// Pages once the card has rested there a moment, so passing through
    /// doesn't page.
    private func schedulePage(to target: PipelineStatus?) {
        guard target != edgeTarget else { return }
        edgeTask?.cancel()
        edgeTarget = target
        guard let target else { return }
        edgeTask = Task {
            try? await Task.sleep(for: Theme.Motion.dragEdgeDwell)
            guard !Task.isCancelled else { return }
            settle = Settle(stage: target)
            Haptics.selection()
            edgeTarget = nil
        }
    }
}

// MARK: - Loading

/// The board in outline: the first column with a few cards, the next one
/// peeking in, as the loaded board pages.
private struct PipelineSkeleton: View {
    var body: some View {
        GeometryReader { proxy in
            HStack(alignment: .top, spacing: Theme.Space.md) {
                column(cards: 3)
                    .frame(width: proxy.size.width - Theme.Space.xxxl - Theme.Space.base)
                column(cards: 2)
            }
            .padding(.horizontal, Theme.Space.base)
            .frame(height: proxy.size.height, alignment: .top)
        }
    }

    private func column(cards: Int) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            Text(SkeletonData.shortLine)
                .font(Theme.Font.caption)
            ForEach(0..<cards, id: \.self) { _ in
                SkeletonCard(lines: 1)
            }
        }
        .foregroundStyle(Theme.Palette.text)
        .padding(Theme.Space.md)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(RoundedRectangle(cornerRadius: Theme.Radius.xl).fill(Theme.Palette.surface))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.xl).strokeBorder(Theme.Palette.border))
    }
}

// MARK: - Column

private struct PipelineColumn: View {
    let status: PipelineStatus
    let model: PipelineModel
    let takeCount: (VideoRoom.ID) -> Int
    let onEditIdea: (Idea) -> Void
    let onEditDate: (ContentItem) -> Void
    /// Where a dragged card is over this column; nil when it leaves.
    let onHover: (CGPoint?) -> Void
    /// A card was dropped here.
    let onDrop: () -> Void

    @State private var isTargeted = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    private var columnFill: Color {
        reduceTransparency ? Theme.Palette.surface : Theme.Palette.surface.opacity(Theme.Tint.columnFill)
    }

    private var items: [ContentItem] { model.items(in: status) }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            // The count is in the stage bar above.
            StageChip(status: status)
                .accessibilityAddTraits(.isHeader)

            ScrollView {
                LazyVStack(spacing: Theme.Space.md) {
                    ForEach(items) { item in
                        PipelineCard(
                            item: item, model: model,
                            missing: model.missing(for: item, takeCount: takeCount),
                            onEditIdea: onEditIdea, onEditDate: onEditDate
                        )
                    }
                    if items.isEmpty {
                        Text("Drag a video here, or long-press one and choose Move to….")
                            .font(Theme.Font.caption)
                            .foregroundStyle(Theme.Palette.textMuted)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity, minHeight: Theme.Size.minTapTarget * 2)
                    }
                }
                .padding(.bottom, Theme.Space.xl)
            }
            .scrollIndicators(.hidden)
            .syncRefreshable { await model.load() }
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
        .onDrop(of: [.text], delegate: ColumnDrop(status: status, model: model, isTargeted: $isTargeted, onHover: onHover, onDrop: onDrop))
        .padding(.vertical, Theme.Space.sm)
    }
}

/// A card dropped on a column moves there. While it's held over the
/// column, its position goes up to the board, which pages near the edges.
private struct ColumnDrop: DropDelegate {
    let status: PipelineStatus
    let model: PipelineModel
    @Binding var isTargeted: Bool
    let onHover: (CGPoint?) -> Void
    let onDrop: () -> Void

    func validateDrop(info: DropInfo) -> Bool {
        info.hasItemsConforming(to: [.text])
    }

    func dropEntered(info: DropInfo) {
        isTargeted = true
        onHover(info.location)
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        onHover(info.location)
        return DropProposal(operation: .move)
    }

    func dropExited(info: DropInfo) {
        isTargeted = false
        onHover(nil)
    }

    func performDrop(info: DropInfo) -> Bool {
        isTargeted = false
        onHover(nil)
        // The board settles on the column the card landed in.
        onDrop()
        guard let provider = info.itemProviders(for: [.text]).first else { return false }
        let status = status
        let model = model
        _ = provider.loadObject(ofClass: NSString.self) { object, _ in
            guard let id = (object as? NSString).map(String.init) else { return }
            Task { @MainActor in
                guard model.item(id: id) != nil else { return }
                await model.move(id, to: status)
            }
        }
        return true
    }
}
