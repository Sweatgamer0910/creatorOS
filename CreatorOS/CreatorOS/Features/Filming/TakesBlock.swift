//
//  TakesBlock.swift
//  CreatorOS
//
//  A room's takes: each one with its length (read from the file), tap to
//  watch it and run Take Check (Features/TakeCheck), long-press to delete,
//  and "Import from Photos" for a take filmed on another camera. Takes
//  stay on this iPhone.
//

import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

struct TakesBlock: View {
    let roomID: VideoRoom.ID
    let library: TakeLibrary
    /// The script Take Check compares takes with.
    var script: Script?
    /// Posts a Take Check summary to the room; nil hides sending.
    var onSendCheck: ((NewContribution) async throws -> Void)?

    @State private var pickedItem: PhotosPickerItem?
    @State private var isImporting = false
    @State private var watching: FilmingTake?
    @State private var deleting: FilmingTake?
    @State private var errorMessage: String?

    private var takes: [FilmingTake] { library.takes(for: roomID) }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            SectionHeader("Takes")
            if takes.isEmpty {
                Text("No takes yet. Start Filming records one with the script over the camera, or import a video you already shot.")
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(takes.enumerated()), id: \.element.id) { index, take in
                        TakeRow(take: take, number: index + 1) { watching = take }
                            .contextMenu {
                                Button("Delete Take", systemImage: "trash", role: .destructive) { deleting = take }
                            }
                            .accessibilityAction(named: "Delete") { deleting = take }
                            // On the take it deletes, so the dialog points at it.
                            .confirmationDialog(
                                "Delete this take?",
                                isPresented: Binding(get: { deleting == take }, set: { if !$0 { deleting = nil } }),
                                titleVisibility: .visible
                            ) {
                                Button("Delete Take", role: .destructive) { library.delete(take) }
                            } message: {
                                Text("The video is removed from this iPhone. This can't be undone.")
                            }
                    }
                }
                .cardSurface()
            }
            PhotosPicker(selection: $pickedItem, matching: .videos) {
                Label(isImporting ? "Importing…" : "Import from Photos", systemImage: "photo.on.rectangle")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.creatorSecondary)
            .disabled(isImporting)
            Text("Takes are saved on this iPhone only. They aren't uploaded to your account.")
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.textMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .onChange(of: pickedItem) { _, item in
            guard let item else { return }
            Task { await importTake(item) }
        }
        .sheet(item: $watching) { take in
            TakeCheckView(
                take: take,
                takeNumber: (takes.firstIndex(of: take) ?? 0) + 1,
                script: script,
                library: library,
                onSend: onSendCheck
            )
        }
        .alert("Couldn't import", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
        .sensoryFeedback(.success, trigger: takes.count) { old, new in new > old }
    }

    private func importTake(_ item: PhotosPickerItem) async {
        isImporting = true
        defer {
            isImporting = false
            pickedItem = nil
        }
        do {
            guard let movie = try await item.loadTransferable(type: PickedMovie.self) else {
                errorMessage = "That video couldn't be read. Try another one."
                return
            }
            let duration = try await FilmingModel.duration(of: movie.url)
            try library.add(movieAt: movie.url, to: roomID, duration: duration, source: .imported)
        } catch {
            errorMessage = "That video couldn't be imported. Check that your iPhone has free space, then try again."
        }
    }
}

private struct TakeRow: View {
    let take: FilmingTake
    let number: Int
    let onWatch: () -> Void

    var body: some View {
        Button(action: onWatch) {
            HStack(spacing: Theme.Space.md) {
                Image(systemName: take.source == .imported ? "photo.on.rectangle" : "video")
                    .foregroundStyle(Teammate.director.tint)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: Theme.Space.xs) {
                    Text("Take \(number)")
                        .font(Theme.Font.bodyLarge)
                        .foregroundStyle(Theme.Palette.text)
                    Text(subtitle)
                        .font(Theme.Font.caption)
                        .foregroundStyle(Theme.Palette.textMuted)
                }
                Spacer()
                if !take.bestFor.isEmpty {
                    Image(systemName: "star.fill")
                        .font(Theme.Font.caption)
                        .foregroundStyle(Theme.Palette.textMuted)
                        .accessibilityHidden(true)
                }
                Text(FilmingModel.formatted(duration: take.duration))
                    .font(Theme.Font.mono)
                    .foregroundStyle(Theme.Palette.text)
                Image(systemName: "play.circle")
                    .foregroundStyle(Theme.Palette.textMuted)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: Theme.Size.minTapTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Take \(number), \(FilmingModel.formatted(duration: take.duration)), \(subtitle)\(bestLabel)")
        .accessibilityHint("Plays the take and checks it against the script")
    }

    private var bestLabel: String {
        let best = ScriptSection.allCases.filter(take.bestFor.contains)
        guard !best.isEmpty else { return "" }
        return ", best take for the \(best.map { $0.title.lowercased() }.formatted(.list(type: .and)))"
    }

    private var subtitle: String {
        let date = take.createdAt.formatted(date: .abbreviated, time: .shortened)
        return take.source == .imported ? "Imported \(date)" : "Filmed \(date)"
    }
}

/// A video picked in Photos, copied to a file the app owns.
nonisolated struct PickedMovie: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(importedContentType: .movie) { received in
            let fileExtension = received.file.pathExtension.isEmpty ? "mov" : received.file.pathExtension
            let copy = URL.temporaryDirectory.appending(path: "import-\(UUID().uuidString).\(fileExtension)")
            try FileManager.default.copyItem(at: received.file, to: copy)
            return PickedMovie(url: copy)
        }
    }
}

#Preview("Takes") {
    ScrollView {
        TakesBlock(roomID: "r1", library: .device)
            .padding(Theme.Space.base)
    }
    .background(Theme.Palette.background)
    .preferredColorScheme(.dark)
}
