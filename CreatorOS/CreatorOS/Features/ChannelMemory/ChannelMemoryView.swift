//
//  ChannelMemoryView.swift
//  CreatorOS
//
//  Settings > Channel Memory. Lists every entry the team reads, by
//  category, each one editable and deletable. Nothing is hidden: no
//  truncation, no filtering, and each entry says who wrote it.
//

import SwiftUI

struct ChannelMemoryView: View {
    @Environment(\.creatorAPI) private var api
    @State private var model: ChannelMemoryModel?

    var body: some View {
        Group {
            if let model {
                ChannelMemoryContent(model: model)
            } else {
                Theme.Palette.background.ignoresSafeArea()
            }
        }
        .navigationTitle("Channel Memory")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            // Created here because the API comes from the environment.
            if model == nil {
                model = ChannelMemoryModel(api: api)
            }
        }
    }
}

private struct ChannelMemoryContent: View {
    @Bindable var model: ChannelMemoryModel
    @Environment(\.creatorAPI) private var api
    @State private var editing: MemoryEditorSheet.Mode?
    @State private var isShowingInterview = false

    var body: some View {
        content
            .scrollContentBackground(.hidden)
            .background(Theme.Palette.background)
            .task { await model.loadIfNeeded() }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        editing = .new
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("Add to Channel Memory")
                    .disabled(model.phase != .loaded)
                }
            }
            .sheet(item: $editing) { mode in
                MemoryEditorSheet(mode: mode, model: model)
            }
            .fullScreenCover(isPresented: $isShowingInterview) {
                MemoryInterviewView(api: api) { saved in
                    model.didImport(saved)
                }
            }
            .alert("Couldn't delete", isPresented: isShowingError, presenting: model.errorMessage) { _ in
                Button("OK", role: .cancel) {}
            } message: { message in
                Text(message)
            }
    }

    @ViewBuilder
    private var content: some View {
        switch model.phase {
        case .loading:
            ProgressView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityLabel("Loading Channel Memory")
        case .failed(let message):
            EmptyStateView(
                systemImage: "exclamationmark.icloud",
                title: "Channel Memory didn't load",
                message: message,
                actionTitle: "Try Again",
                action: { Task { await model.load() } }
            )
            .frame(maxHeight: .infinity)
        case .loaded where model.isEmpty:
            ScrollView {
                VStack(spacing: Theme.Space.lg) {
                    MemoryExplainer()
                    EmptyStateView(
                        systemImage: "brain",
                        title: "Your team doesn't know your channel yet",
                        message: "Answer five short questions about your viewers, your voice and your format, or add things one at a time with +.",
                        actionTitle: "Start the Interview",
                        action: { isShowingInterview = true }
                    )
                }
                .padding(Theme.Space.base)
            }
        case .loaded:
            MemoryList(model: model, editing: $editing)
        }
    }

    private var isShowingError: Binding<Bool> {
        Binding(get: { model.errorMessage != nil }, set: { if !$0 { model.errorMessage = nil } })
    }
}

/// The promise at the top of the screen: who reads this, and that it's all here.
private struct MemoryExplainer: View {
    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            // Six glyphs grow with text size; two rows of three when one
            // row won't fit.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Theme.Space.xs) {
                    ForEach(Teammate.allCases) { TeammateGlyph(teammate: $0) }
                }
                VStack(alignment: .leading, spacing: Theme.Space.xs) {
                    HStack(spacing: Theme.Space.xs) {
                        ForEach(Teammate.allCases.prefix(3)) { TeammateGlyph(teammate: $0) }
                    }
                    HStack(spacing: Theme.Space.xs) {
                        ForEach(Teammate.allCases.dropFirst(3)) { TeammateGlyph(teammate: $0) }
                    }
                }
            }
            .accessibilityHidden(true)
            Text("Every teammate reads all of this before they write.")
                .font(Theme.Font.h3)
                .foregroundStyle(Theme.Palette.text)
            Text("This is everything the team knows about your channel. Nothing is hidden: change or delete anything, and the team stops using it right away.")
                .font(Theme.Font.body)
                .foregroundStyle(Theme.Palette.textMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .cardSurface()
        .accessibilityElement(children: .combine)
    }
}

private struct MemoryList: View {
    @Bindable var model: ChannelMemoryModel
    @Binding var editing: MemoryEditorSheet.Mode?
    /// The entry waiting for the creator to confirm its deletion.
    @State private var pendingDelete: ChannelMemoryEntry?

    var body: some View {
        List {
            Section {
                MemoryExplainer()
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }
            ForEach(model.sections, id: \.category) { section in
                Section {
                    ForEach(section.entries) { entry in
                        Button {
                            editing = .edit(entry)
                        } label: {
                            MemoryRow(entry: entry)
                        }
                        .swipeActions(allowsFullSwipe: false) {
                            // No destructive role: that would animate the
                            // row away before the creator has confirmed.
                            Button {
                                pendingDelete = entry
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                            .tint(Theme.Palette.danger)
                        }
                        .contextMenu {
                            Button("Edit", systemImage: "pencil") { editing = .edit(entry) }
                            Button("Delete", systemImage: "trash", role: .destructive) {
                                pendingDelete = entry
                            }
                        }
                        // On the entry it deletes, so the dialog points at it.
                        .confirmationDialog("Delete this from Channel Memory?", isPresented: isConfirmingDelete(of: entry), titleVisibility: .visible) {
                            Button("Delete", role: .destructive) {
                                Task { await model.delete(entry) }
                            }
                        } message: {
                            Text("The team stops using it right away.")
                        }
                    }
                } header: {
                    Label(section.category.label, systemImage: section.category.systemImage)
                } footer: {
                    Text(section.category.explanation)
                }
            }
        }
        .syncRefreshable { await model.load() }
        .sensoryFeedback(.impact(weight: .light), trigger: model.entries.count) { old, new in new < old }
    }

    private func isConfirmingDelete(of entry: ChannelMemoryEntry) -> Binding<Bool> {
        Binding(
            get: { pendingDelete?.id == entry.id },
            set: { if !$0 { pendingDelete = nil } }
        )
    }
}

/// One entry, in full, with who wrote it.
private struct MemoryRow: View {
    let entry: ChannelMemoryEntry

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            Text(entry.text)
                .font(Theme.Font.bodyLarge)
                .foregroundStyle(Theme.Palette.text)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: Theme.Space.xs) {
                if case .teammate(let teammate) = entry.source {
                    Image(systemName: teammate.systemImage)
                        .foregroundStyle(teammate.tint)
                        .accessibilityHidden(true)
                    Text("Added by \(teammate.displayName), kept by you")
                } else {
                    Text("Added by you")
                }
                Text("·").accessibilityHidden(true)
                Text(entry.createdAt, format: .dateTime.month().day())
            }
            .font(Theme.Font.caption)
            .foregroundStyle(Theme.Palette.textMuted)
            PendingSyncBadge(kind: .memory, id: entry.id)
        }
        .padding(.vertical, Theme.Space.xs)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Edit")
    }
}

#Preview("Channel Memory") {
    NavigationStack {
        ChannelMemoryView()
    }
    .environment(\.creatorAPI, MockCreatorAPI(latency: .zero))
    .preferredColorScheme(.dark)
}

#Preview("Empty") {
    NavigationStack {
        ChannelMemoryView()
    }
    .environment(\.creatorAPI, MockCreatorAPI(latency: .zero, memory: []))
    .preferredColorScheme(.dark)
}
