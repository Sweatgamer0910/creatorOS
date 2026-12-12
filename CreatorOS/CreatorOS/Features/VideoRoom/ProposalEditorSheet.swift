//
//  ProposalEditorSheet.swift
//  CreatorOS
//
//  Edit a teammate's proposal before accepting it: the Researcher's brief,
//  a Packager title, or a thumbnail brief. Saving accepts the edited text.
//

import SwiftUI

struct ProposalEditorSheet: View {
    let navigationTitle: String
    let footer: String
    let acceptTitle: String
    let lines: ClosedRange<Int>
    let onSave: (String) async throws -> Void

    private let original: String
    @State private var text: String
    @State private var isSaving = false
    @State private var errorMessage: String?
    @Environment(\.dismiss) private var dismiss

    init(
        navigationTitle: String,
        footer: String,
        text: String,
        acceptTitle: String = "Accept",
        lines: ClosedRange<Int> = 8...30,
        onSave: @escaping (String) async throws -> Void
    ) {
        self.navigationTitle = navigationTitle
        self.footer = footer
        self.acceptTitle = acceptTitle
        self.lines = lines
        self.onSave = onSave
        original = text
        _text = State(initialValue: text)
    }

    private var trimmed: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(navigationTitle, text: $text, axis: .vertical)
                        .font(Theme.Font.bodyLarge)
                        .lineLimit(lines)
                } footer: {
                    Text(footer)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.Palette.background)
            .navigationTitle(navigationTitle)
            .navigationBarTitleDisplayMode(.inline)
            .interactiveDismissDisabled(trimmed != original || isSaving)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if isSaving {
                        ProgressView()
                    } else {
                        Button(acceptTitle, action: save)
                            .disabled(trimmed.isEmpty)
                    }
                }
            }
            .alert("Couldn't save", isPresented: isShowingError, presenting: errorMessage) { _ in
                Button("OK", role: .cancel) {}
            } message: { message in
                Text(message)
            }
        }
    }

    private var isShowingError: Binding<Bool> {
        Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })
    }

    private func save() {
        isSaving = true
        Task {
            do {
                try await onSave(trimmed)
                dismiss()
            } catch {
                errorMessage = ChannelMemoryModel.message(for: error)
            }
            isSaving = false
        }
    }
}

extension ProposalEditorSheet {
    /// The right editor for a proposal's target.
    static func editing(_ contribution: Contribution, model: RoomResearchModel) -> ProposalEditorSheet {
        switch contribution.target {
        case .titleOptions:
            ProposalEditorSheet(
                navigationTitle: "Edit Title",
                footer: "Keeping it adds it to this video's title options.",
                text: PackagingText.title(from: contribution.body),
                acceptTitle: "Keep",
                lines: 2...4
            ) { try await model.acceptPackaging(contribution, editedText: $0) }
        case .shotList:
            ProposalEditorSheet(
                navigationTitle: "Edit Shots",
                footer: "One shot per line. Adding them puts them on this video's shot list.",
                text: contribution.body,
                acceptTitle: "Add Shots",
                lines: 6...20
            ) { try await model.acceptShots(contribution, editedText: $0) }
        case .thumbnail:
            ProposalEditorSheet(
                navigationTitle: "Edit Thumbnail Brief",
                footer: "Saving makes this the video's thumbnail brief.",
                text: contribution.body,
                lines: 5...12
            ) { try await model.acceptPackaging(contribution, editedText: $0) }
        default:
            ProposalEditorSheet(
                navigationTitle: "Edit Brief",
                footer: "Saving makes this the video's brief and hands it to the Writer.",
                text: contribution.body
            ) { try await model.accept(contribution, editedBody: $0) }
        }
    }
}

#Preview("Edit brief") {
    ProposalEditorSheet(
        navigationTitle: "Edit Brief",
        footer: "Saving makes this the video's brief and hands it to the Writer.",
        text: SampleData.contributions[0].body
    ) { _ in }
    .preferredColorScheme(.dark)
}
