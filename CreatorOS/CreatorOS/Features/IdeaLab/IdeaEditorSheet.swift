//
//  IdeaEditorSheet.swift
//  CreatorOS
//
//  Edit an idea's title and notes, and optionally put it in a series with
//  an episode number.
//

import SwiftUI

struct IdeaEditorSheet: View {
    let series: [Series]
    /// Suggested episode number when the idea joins a series.
    let nextEpisode: (Series.ID) -> Int
    let onSave: (Idea) async throws -> Void

    private let original: Idea
    @State private var draft: Idea
    @State private var isSaving = false
    @State private var errorMessage: String?
    @Environment(\.dismiss) private var dismiss

    init(
        idea: Idea,
        series: [Series],
        nextEpisode: @escaping (Series.ID) -> Int,
        onSave: @escaping (Idea) async throws -> Void
    ) {
        self.original = idea
        self.series = series
        self.nextEpisode = nextEpisode
        self.onSave = onSave
        _draft = State(initialValue: idea)
    }

    private var hasChanges: Bool { draft != original }
    private var canSave: Bool {
        !draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !isSaving
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Title", text: $draft.title, axis: .vertical)
                        .font(Theme.Font.bodyLarge)
                    TextField("Notes: hook, angle, references", text: notesBinding, axis: .vertical)
                        .font(Theme.Font.body)
                        .lineLimit(3...10)
                }
                IdeaSeriesSection(draft: $draft, series: series, nextEpisode: nextEpisode)
            }
            .scrollContentBackground(.hidden)
            .background(Theme.Palette.background)
            .navigationTitle("Edit Idea")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if isSaving {
                        ProgressView()
                    } else {
                        Button("Save") { save() }
                            .disabled(!canSave || !hasChanges)
                    }
                }
            }
            // Don't lose edits to an accidental swipe down.
            .interactiveDismissDisabled(hasChanges)
            .alert("Couldn't save", isPresented: isShowingError, presenting: errorMessage) { _ in
                Button("OK", role: .cancel) {}
            } message: { message in
                Text(message)
            }
        }
    }

    private var notesBinding: Binding<String> {
        Binding(
            get: { draft.notes ?? "" },
            set: { draft.notes = $0.isEmpty ? nil : $0 }
        )
    }

    private var isShowingError: Binding<Bool> {
        Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )
    }

    private func save() {
        isSaving = true
        Task {
            do {
                try await onSave(draft)
                dismiss()
            } catch {
                errorMessage = IdeaLabModel.message(for: error)
            }
            isSaving = false
        }
    }
}

/// Series picker plus an optional episode number.
private struct IdeaSeriesSection: View {
    @Binding var draft: Idea
    let series: [Series]
    let nextEpisode: (Series.ID) -> Int

    var body: some View {
        Section {
            Picker("Series", selection: seriesBinding) {
                Text("None").tag(Series.ID?.none)
                ForEach(series) { item in
                    Text(item.title).tag(Series.ID?.some(item.id))
                }
            }
            if let seriesId = draft.seriesId {
                Toggle("Episode number", isOn: Binding(
                    get: { draft.episodeNumber != nil },
                    set: { draft.episodeNumber = $0 ? nextEpisode(seriesId) : nil }
                ))
                if let episode = draft.episodeNumber {
                    Stepper("Episode \(episode)", value: Binding(
                        get: { episode },
                        set: { draft.episodeNumber = $0 }
                    ), in: 1...999)
                }
            }
        } header: {
            Text("Series")
        } footer: {
            Text(
                series.isEmpty
                    ? "You don't have any series yet. Create one in CreatorOS on the web to group ideas into episodes."
                    : "Group ideas into a series to plan episodes in order."
            )
        }
    }

    private var seriesBinding: Binding<Series.ID?> {
        Binding(
            get: { draft.seriesId },
            set: { newValue in
                guard newValue != draft.seriesId else { return }
                draft.seriesId = newValue
                // A new series starts at its next free episode; no series, no episode.
                draft.episodeNumber = newValue.map(nextEpisode)
            }
        )
    }
}

#Preview {
    IdeaEditorSheet(
        idea: SampleData.ideas[0],
        series: SampleData.series,
        nextEpisode: { _ in 2 },
        onSave: { _ in }
    )
    .preferredColorScheme(.dark)
}
