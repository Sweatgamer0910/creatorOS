//
//  FilmingSection.swift
//  CreatorOS
//
//  The room's Shot list and filming: the Director's shot suggestions per
//  beat (A-roll, B-roll, screen recordings), the shot list and a filming
//  checklist (both editable), the room's takes with their Take Check
//  summaries, and "Start Filming", which
//  opens the camera with the script over it (Features/Filming). The
//  checklist is rules-based and works on every device; only the shot
//  suggestions need the team.
//

import SwiftUI

struct FilmingSection: View {
    let model: RoomResearchModel
    let onEdit: (Contribution) -> Void

    @State private var isEditingShots = false
    @State private var isEditingChecklist = false
    @State private var isFilming = false
    @State private var isReading = false
    @Environment(\.localStore) private var store

    /// Takes belong to whoever is using the app: the account, or this
    /// iPhone when signed out (and in previews).
    private var takeLibrary: TakeLibrary { .library(for: store?.owner ?? .device) }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.lg) {
            RoomSectionTitle(title: "Shot list and filming", systemImage: Teammate.director.systemImage)
            if model.script == nil {
                Text("Write this video's script first. The Director plans shots from the final script, beat by beat.")
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ShotsBlock(model: model, onEdit: onEdit, onEditList: { isEditingShots = true })
            ChecklistBlock(model: model, onEdit: { isEditingChecklist = true })
            if let room = model.room {
                TakesBlock(
                    roomID: room.id, library: takeLibrary, script: model.script,
                    onSendCheck: { try await model.sendTakeCheck($0) }
                )
                ForEach(model.takeChecks) { check in
                    ContributionCard(
                        contribution: check,
                        acceptTitle: "Got It",
                        allowsEdit: false,
                        onAccept: { Task { await model.decide(check, status: .accepted) } },
                        onDismiss: { Task { await model.decide(check, status: .dismissed) } }
                    )
                }
            }
            startFilming
        }
        .sheet(isPresented: $isEditingShots) {
            LineListEditorSheet(
                title: "Shot List",
                placeholder: "Body 2 · B-roll: what to film",
                footer: "One shot per line. Start with A-roll:, B-roll: or Screen recording: to set its kind.",
                lines: model.room?.shotList ?? []
            ) { await model.saveShotList($0) }
        }
        .sheet(isPresented: $isEditingChecklist) {
            ChecklistEditorSheet(items: model.checklist) { await model.saveChecklist($0) }
        }
        .fullScreenCover(isPresented: $isFilming) {
            if let room = model.room {
                FilmingView(roomID: room.id, script: model.script, library: takeLibrary)
            }
        }
        .fullScreenCover(isPresented: $isReading) {
            if let script = model.script {
                TeleprompterView(script: script)
            }
        }
    }

    /// The one amber action for this part of the room, plus the
    /// full-screen Teleprompter for filming on another camera.
    @ViewBuilder
    private var startFilming: some View {
        if model.room != nil {
            VStack(spacing: Theme.Space.sm) {
                Button {
                    isFilming = true
                } label: {
                    Label("Start Filming", systemImage: "video.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(PrimaryButtonStyle())
                .accessibilityHint(hasReadableScript
                    ? "Opens the camera with this video's script over it"
                    : "Opens the camera")
                if hasReadableScript {
                    Button("Teleprompter Only", systemImage: "text.alignleft") { isReading = true }
                        .font(Theme.Font.caption.weight(.medium))
                        .frame(minHeight: Theme.Size.minTapTarget)
                        .accessibilityHint("Reads the script full screen, for filming on another camera")
                }
            }
        }
    }

    private var hasReadableScript: Bool {
        model.script.map { !$0.readableSections.isEmpty } ?? false
    }
}

// MARK: - Shots

private struct ShotsBlock: View {
    let model: RoomResearchModel
    let onEdit: (Contribution) -> Void
    let onEditList: () -> Void

    private var proposals: [Contribution] { model.packagingProposals(for: .shotList) }
    private var isPlanning: Bool {
        if case .directing = model.work?.job { true } else { false }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            HStack {
                Eyebrow(text: "Shot list")
                Spacer()
                Button("Edit", action: onEditList)
                    .font(Theme.Font.caption.weight(.medium))
                    .frame(minWidth: Theme.Size.minTapTarget, minHeight: Theme.Size.minTapTarget)
                    .accessibilityLabel("Edit the shot list")
            }
            if model.shots.isEmpty {
                Text("No shots yet. Add your own with Edit, or ask the Director.")
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Palette.textMuted)
            } else {
                ShotList(shots: model.shots)
            }
            if let work = model.work, isPlanning {
                TeammateWorking(work: work)
            }
            ForEach(proposals) { proposal in
                ContributionCard(
                    contribution: proposal,
                    isSample: model.usesSampleAnswers,
                    acceptTitle: "Add Shots",
                    onAccept: { accept(proposal) },
                    onEdit: { onEdit(proposal) },
                    onDismiss: { Task { await model.decide(proposal, status: .dismissed) } }
                )
            }
            if proposals.isEmpty && !isPlanning && model.availability.isReady && model.script != nil {
                Button("Ask the Director for Shots", systemImage: Teammate.director.systemImage, action: model.askForShots)
                    .buttonStyle(SecondaryButtonStyle())
                    .disabled(model.work != nil)
            }
        }
    }

    private func accept(_ proposal: Contribution) {
        Task {
            do {
                try await model.acceptShots(proposal)
            } catch {
                model.errorMessage = ChannelMemoryModel.message(for: error)
            }
        }
    }
}

private struct ShotList: View {
    let shots: [Shot]

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            ForEach(Array(shots.enumerated()), id: \.offset) { _, shot in
                HStack(alignment: .firstTextBaseline, spacing: Theme.Space.sm) {
                    Image(systemName: shot.kind.systemImage)
                        .foregroundStyle(Teammate.director.tint)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: Theme.Space.xs) {
                        if let beat = shot.beat {
                            Text(shot.kind == .other ? beat : "\(beat) · \(shot.kind.rawValue)")
                                .font(Theme.Font.caption)
                                .foregroundStyle(Theme.Palette.textMuted)
                        } else if shot.kind != .other {
                            Text(shot.kind.rawValue)
                                .font(Theme.Font.caption)
                                .foregroundStyle(Theme.Palette.textMuted)
                        }
                        Text(shot.description)
                            .font(Theme.Font.body)
                            .foregroundStyle(Theme.Palette.text)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel([shot.beat, shot.kind.accessibilityName, shot.description].compactMap { $0 }.joined(separator: ", "))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }
}

// MARK: - Checklist

private struct ChecklistBlock: View {
    let model: RoomResearchModel
    let onEdit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            HStack {
                Eyebrow(text: "Filming checklist")
                Spacer()
                Button("Edit", action: onEdit)
                    .font(Theme.Font.caption.weight(.medium))
                    .frame(minWidth: Theme.Size.minTapTarget, minHeight: Theme.Size.minTapTarget)
                    .accessibilityLabel("Edit the filming checklist")
            }
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                ForEach(model.checklist) { item in
                    ChecklistRow(item: item) { Task { await model.toggle(item) } }
                }
            }
            .cardSurface()
            HStack(alignment: .firstTextBaseline) {
                Text("Built from your script and shot list by simple rules, not AI. Works on every iPhone.")
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
                if model.isChecklistSaved {
                    Spacer(minLength: Theme.Space.sm)
                    Button("Update") { Task { await model.rebuildChecklist() } }
                        .font(Theme.Font.caption.weight(.medium))
                        .frame(minHeight: Theme.Size.minTapTarget)
                        .accessibilityHint("Adds anything new the script or shot list calls for")
                }
            }
        }
    }
}

private struct ChecklistRow: View {
    let item: ChecklistItem
    let onToggle: () -> Void

    var body: some View {
        Button(action: onToggle) {
            HStack(alignment: .firstTextBaseline, spacing: Theme.Space.sm) {
                Image(systemName: item.isDone ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(item.isDone ? Theme.Palette.teal : Theme.Palette.textMuted)
                    // The value says done or not; the symbol's name adds noise.
                    .accessibilityHidden(true)
                Text(item.text)
                    .font(Theme.Font.body)
                    .foregroundStyle(item.isDone ? Theme.Palette.textMuted : Theme.Palette.text)
                    .strikethrough(item.isDone)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .frame(minHeight: Theme.Size.minTapTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: item.isDone)
        .accessibilityValue(item.isDone ? "Done" : "Not done")
        .accessibilityAddTraits(item.isDone ? [.isSelected] : [])
    }
}

// MARK: - Editors

/// Edit a list of text lines: change, add, delete and reorder.
struct LineListEditorSheet: View {
    private struct Line: Identifiable {
        let id = UUID()
        var text: String
    }

    let title: String
    let placeholder: String
    let footer: String
    let onSave: ([String]) async -> Void

    @State private var lines: [Line]
    @Environment(\.dismiss) private var dismiss

    init(title: String, placeholder: String, footer: String, lines: [String], onSave: @escaping ([String]) async -> Void) {
        self.title = title
        self.placeholder = placeholder
        self.footer = footer
        self.onSave = onSave
        _lines = State(initialValue: lines.map { Line(text: $0) })
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach($lines) { $line in
                        TextField(placeholder, text: $line.text, axis: .vertical)
                            .font(Theme.Font.body)
                    }
                    .onDelete { lines.remove(atOffsets: $0) }
                    .onMove { lines.move(fromOffsets: $0, toOffset: $1) }
                    Button("Add a Line", systemImage: "plus") { lines.append(Line(text: "")) }
                } footer: {
                    Text(footer)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.Palette.background)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let kept = lines.map { $0.text.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
                        Task {
                            await onSave(kept)
                            dismiss()
                        }
                    }
                }
                ToolbarItem(placement: .topBarLeading) { EditButton() }
            }
        }
    }
}

/// Edit the checklist's wording and order, add or delete items. Ticks stay.
struct ChecklistEditorSheet: View {
    let onSave: ([ChecklistItem]) async -> Void

    @State private var items: [ChecklistItem]
    @Environment(\.dismiss) private var dismiss

    init(items: [ChecklistItem], onSave: @escaping ([ChecklistItem]) async -> Void) {
        self.onSave = onSave
        _items = State(initialValue: items)
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach($items) { $item in
                        TextField("Something to do", text: $item.text, axis: .vertical)
                            .font(Theme.Font.body)
                    }
                    .onDelete { items.remove(atOffsets: $0) }
                    .onMove { items.move(fromOffsets: $0, toOffset: $1) }
                    Button("Add an Item", systemImage: "plus") { items.append(ChecklistItem(text: "")) }
                } footer: {
                    Text("Your changes are kept. Update adds anything new the rules call for, without removing yours.")
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.Palette.background)
            .navigationTitle("Filming Checklist")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let kept = items.filter { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
                        Task {
                            await onSave(kept)
                            dismiss()
                        }
                    }
                }
                ToolbarItem(placement: .topBarLeading) { EditButton() }
            }
        }
    }
}

#Preview("Filming") {
    @Previewable @State var model = RoomResearchModel(
        idea: SampleData.ideas[0],
        api: MockCreatorAPI(latency: .zero),
        engine: MockTeamEngine(wordDelay: .zero)
    )
    ScrollView {
        FilmingSection(model: model, onEdit: { _ in })
            .padding(Theme.Space.base)
    }
    .background(Theme.Palette.background)
    .task { await model.load() }
    .preferredColorScheme(.dark)
}

#Preview("Shot list editor") {
    LineListEditorSheet(
        title: "Shot List",
        placeholder: "Body 2 · B-roll: what to film",
        footer: "One shot per line.",
        lines: SampleData.rooms[0].shotList
    ) { _ in }
    .preferredColorScheme(.dark)
}
