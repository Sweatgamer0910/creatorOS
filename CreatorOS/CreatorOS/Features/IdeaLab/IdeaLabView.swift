//
//  IdeaLabView.swift
//  CreatorOS
//
//  The Ideas tab: capture first (the bar along the bottom, above the
//  keyboard), then find later: search over titles, notes and series,
//  filters and sort in the toolbar, and series as sections with their
//  progress. Tapping an idea opens its Video Room, the one home for a
//  video; editing is in the context menu and on the room's title.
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

    @State private var query = ""
    @State private var progress: IdeaBoard.Progress = .all
    @State private var seriesFilter: IdeaBoard.SeriesFilter = .any
    @AppStorage("ideas.sort") private var sort: IdeaBoard.Sort = .newest
    @State private var editing: Idea?
    @State private var researching: Idea?
    @State private var openedSeries: Series?
    @State private var pendingDelete: Idea?
    @Namespace private var zoom
    @FocusState private var isCaptureFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var isFiltered: Bool { progress != .all || seriesFilter != .any }

    var body: some View {
        let sections = model.board.sections(matching: query, progress: progress, series: seriesFilter, sortedBy: sort)
        List {
            if let refreshError = model.refreshError {
                InlineErrorBanner(message: refreshError) {
                    Task { await model.load() }
                }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }
            content(sections)
        }
        .scrollContentBackground(.hidden)
        .background(Theme.Palette.background)
        .searchable(text: $query, prompt: "Titles, notes and series")
        .toolbar { filterMenu }
        // Capture stays at the bottom, above the keyboard when it's up.
        .studioBottomBar { captureBar }
        .syncRefreshable { await model.load() }
        .task { await model.loadIfNeeded() }
        .onChange(of: IdeaImporter.shared.importCount) {
            // Ideas arrived from the share sheet; show them.
            Task { await model.load() }
        }
        .onChange(of: TeamDesk.shared.changeCount) {
            // A room renamed, a stage moved, a card made: keep rows true.
            Task { await model.load() }
        }
        .animation(reduceMotion ? nil : Theme.Motion.snappy, value: sections)
        .tabDestination(item: $researching) { idea in
            RoomResearchView(idea: idea)
                .zoomDestination(id: idea.id, in: zoom)
        }
        .tabDestination(item: $openedSeries) { series in
            SeriesView(series: series, model: model)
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

    // MARK: Capture

    private var captureBar: some View {
        CaptureBar(
            text: $model.draftTitle,
            link: model.draftLink,
            isSaving: model.isCapturing,
            isFocused: $isCaptureFocused,
            onTextChange: model.draftChanged,
            onRemoveLink: { model.draftLink = nil },
            onSubmit: capture
        )
        .animation(Theme.Motion.standard(reduceMotion: reduceMotion), value: model.draftLink)
    }

    private func capture() {
        // Keep the keyboard up for the next idea.
        isCaptureFocused = true
        Task {
            await model.capture()
            isCaptureFocused = true
        }
    }

    // MARK: The list

    @ViewBuilder
    private func content(_ sections: [IdeaBoard.Section]) -> some View {
        switch model.phase {
        case .loading:
            // One row holding the outline, so VoiceOver hears "Loading"
            // once rather than once per placeholder.
            SkeletonRows(SkeletonData.ideas) { IdeaRow(item: IdeaBoard.Item(idea: $0, stage: .idea, series: nil)) }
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
                message: "Type an idea in the bar below and press Return to save it. Paste a link and it's kept as research. Tap an idea to open its video room."
            )
            .listRowBackground(Color.clear)
        case .loaded where sections.isEmpty:
            EmptyStateView(
                systemImage: "magnifyingglass",
                title: "No ideas match",
                message: query.isEmpty ? "Nothing fits these filters." : "Nothing in titles, notes or series matches \u{201C}\(query)\u{201D}.",
                actionTitle: isFiltered ? "Clear Filters" : nil,
                action: isFiltered ? { clearFilters() } : nil
            )
            .listRowBackground(Color.clear)
        case .loaded:
            ForEach(Array(sections.enumerated()), id: \.element.id) { index, section in
                Section {
                    ForEach(section.items) { item in
                        row(item)
                            .studioListRow()
                    }
                } header: {
                    if let series = section.series, let progress = section.progress {
                        SeriesHeader(series: series, progress: progress) { openedSeries = series }
                    } else if sections.count > 1 {
                        // Only to set loose ideas apart from the series.
                        SectionHeader("Not in a Series")
                            .textCase(nil)
                    }
                } footer: {
                    if index == sections.count - 1, isDeviceOnly(api) {
                        Text("Saved on this iPhone. Sign in to upload your ideas to your account.")
                    }
                }
            }
        }
    }

    private func row(_ item: IdeaBoard.Item) -> some View {
        let idea = item.idea
        return Button {
            researching = idea
        } label: {
            IdeaRow(item: item)
        }
        .zoomSource(id: idea.id, in: zoom)
        .contextMenu { menu(for: idea) }
        // The same first items as the menu.
        .swipeActions(edge: .leading) {
            Button { researching = idea } label: {
                Label("Open Room", systemImage: "door.left.hand.open")
            }
            .tint(Theme.Palette.Team.researcher)
            scriptButton(for: idea)
                .tint(Theme.Palette.Team.writer)
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            // No destructive role: that would animate the row away
            // before the user has confirmed.
            Button { pendingDelete = idea } label: {
                Label("Delete", systemImage: "trash")
            }
            .tint(Theme.Palette.danger)
        }
        // On the row that asked, so it points at that idea.
        .confirmationDialog("Delete this idea?", isPresented: isConfirmingDelete(of: idea), titleVisibility: .visible) {
            Button("Delete Idea", role: .destructive) {
                Task { await model.delete(idea) }
            }
        } message: {
            Text("\u{201C}\(idea.title)\u{201D} will be removed. This can't be undone.")
        }
    }

    @ViewBuilder
    private func menu(for idea: Idea) -> some View {
        Button("Open Room", systemImage: "door.left.hand.open") { researching = idea }
        scriptButton(for: idea)
        Button("Edit", systemImage: "pencil") { editing = idea }
        if !model.series.isEmpty {
            Menu("Move to Series", systemImage: "square.stack") {
                ForEach(model.series) { series in
                    Button {
                        Task { await model.move(idea, toSeries: series.id) }
                    } label: {
                        if idea.seriesId == series.id {
                            Label(series.title, systemImage: "checkmark")
                        } else {
                            Text(series.title)
                        }
                    }
                }
                if idea.seriesId != nil {
                    Divider()
                    Button("Take Out of Series", systemImage: "minus.circle") {
                        Task { await model.move(idea, toSeries: nil) }
                    }
                }
            }
        }
        Divider()
        Button("Delete", systemImage: "trash", role: .destructive) { pendingDelete = idea }
    }

    /// Open Script when the idea has one, else Start Script.
    @ViewBuilder
    private func scriptButton(for idea: Idea) -> some View {
        if model.script(for: idea) != nil {
            Button("Open Script", systemImage: "doc.text") { model.openScript(for: idea) }
        } else {
            Button("Start Script", systemImage: "doc.badge.plus") {
                Task { await model.startScript(for: idea) }
            }
        }
    }

    // MARK: Filters

    @ToolbarContentBuilder
    private var filterMenu: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Menu {
                Section("Sort By") {
                    Picker("Sort By", selection: $sort) {
                        ForEach(IdeaBoard.Sort.allCases) { Text($0.label).tag($0) }
                    }
                }
                Section("Show") {
                    Picker("Show", selection: $progress) {
                        ForEach(IdeaBoard.Progress.allCases) { Text($0.label).tag($0) }
                    }
                }
                if !model.series.isEmpty {
                    Section("Series") {
                        Picker("Series", selection: $seriesFilter) {
                            Text("Any Series").tag(IdeaBoard.SeriesFilter.any)
                            ForEach(model.series) { Text($0.title).tag(IdeaBoard.SeriesFilter.series($0.id)) }
                            Text("Not in a Series").tag(IdeaBoard.SeriesFilter.none)
                        }
                    }
                }
                if isFiltered {
                    Button("Clear Filters", systemImage: "xmark.circle") { clearFilters() }
                }
            } label: {
                Label("Sort and Filter", systemImage: isFiltered
                      ? "line.3.horizontal.decrease.circle.fill"
                      : "line.3.horizontal.decrease.circle")
            }
            .accessibilityValue(isFiltered ? "Filtered. Sorted by \(sort.label)" : "Sorted by \(sort.label)")
        }
    }

    private func clearFilters() {
        progress = .all
        seriesFilter = .any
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

/// "30-Day Challenges   4 of 10 published  ›", opening the series.
private struct SeriesHeader: View {
    let series: Series
    let progress: IdeaBoard.SeriesProgress
    let onOpen: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Button(action: onOpen) {
            HStack(alignment: .firstTextBaseline, spacing: Theme.Space.sm) {
                // At accessibility sizes the name and the count stack, so
                // neither breaks mid-word.
                let layout = typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.Space.xs))
                    : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: Theme.Space.sm))
                layout {
                    Text(series.title)
                        .foregroundStyle(Theme.Palette.text)
                    if !typeSize.isAccessibilitySize {
                        Spacer(minLength: Theme.Space.sm)
                    }
                    Text(progress.label)
                        .foregroundStyle(Theme.Palette.textMuted)
                        .monospacedDigit()
                }
                if typeSize.isAccessibilitySize {
                    Spacer(minLength: 0)
                }
                Image(systemName: "chevron.right")
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .accessibilityHidden(true)
            }
            .font(Theme.Font.body.weight(.semibold))
            .textCase(nil)
            .frame(minHeight: Theme.Size.minTapTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(series.title), \(progress.label)")
        .accessibilityHint("Opens the series")
        .accessibilityAddTraits(.isHeader)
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
