//
//  MemoryEditorSheet.swift
//  CreatorOS
//
//  Add or edit one Channel Memory entry. Entries a teammate added can be
//  edited like any other; who added it stays visible on the list.
//

import SwiftUI

struct MemoryEditorSheet: View {
    enum Mode: Identifiable, Hashable {
        case new
        case edit(ChannelMemoryEntry)

        var id: String {
            switch self {
            case .new: "new"
            case .edit(let entry): entry.id
            }
        }
    }

    let mode: Mode
    let model: ChannelMemoryModel

    @State private var category: MemoryCategory
    @State private var text: String
    @State private var isSaving = false
    @State private var isConfirmingDelete = false
    @State private var errorMessage: String?
    @FocusState private var isFocused: Bool
    @Environment(\.dismiss) private var dismiss

    init(mode: Mode, model: ChannelMemoryModel) {
        self.mode = mode
        self.model = model
        switch mode {
        case .new:
            _category = State(initialValue: .voice)
            _text = State(initialValue: "")
        case .edit(let entry):
            _category = State(initialValue: entry.category)
            _text = State(initialValue: entry.text)
        }
    }

    private var trimmedText: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var hasChanges: Bool {
        switch mode {
        case .new: !trimmedText.isEmpty
        case .edit(let entry): entry.category != category || entry.text != trimmedText
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Category", selection: $category) {
                        ForEach(MemoryCategory.allCases) { category in
                            Label(category.label, systemImage: category.systemImage).tag(category)
                        }
                    }
                } footer: {
                    Text(category.explanation)
                }
                Section {
                    TextField("What should the team know?", text: $text, axis: .vertical)
                        .font(Theme.Font.bodyLarge)
                        .lineLimit(3...12)
                        .focused($isFocused)
                }
                if case .edit = mode {
                    Section {
                        Button("Delete Entry", role: .destructive) { isConfirmingDelete = true }
                            .confirmationDialog("Delete this from Channel Memory?", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
                                Button("Delete", role: .destructive, action: delete)
                            } message: {
                                Text("The team stops using it right away.")
                            }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .studioSheet(.full)
            .navigationTitle(mode == .new ? "Add to Memory" : "Edit Memory")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .interactiveDismissDisabled(hasChanges || isSaving)
            .onAppear { if case .new = mode { isFocused = true } }
            .alert("Couldn't save", isPresented: isShowingError, presenting: errorMessage) { _ in
                Button("OK", role: .cancel) {}
            } message: { message in
                Text(message)
            }
        }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Cancel") { dismiss() }
        }
        ToolbarItem(placement: .confirmationAction) {
            if isSaving {
                ProgressView()
            } else {
                Button("Save", action: save)
                    .disabled(trimmedText.isEmpty || !hasChanges)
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
                switch mode {
                case .new:
                    try await model.add(NewMemoryEntry(category: category, text: trimmedText))
                case .edit(var entry):
                    entry.category = category
                    entry.text = trimmedText
                    try await model.save(entry)
                }
                dismiss()
            } catch {
                errorMessage = ChannelMemoryModel.message(for: error)
            }
            isSaving = false
        }
    }

    private func delete() {
        guard case .edit(let entry) = mode else { return }
        dismiss()
        Task { await model.delete(entry) }
    }
}

#Preview("Edit") {
    MemoryEditorSheet(
        mode: .edit(SampleData.channelMemory[0]),
        model: ChannelMemoryModel(api: MockCreatorAPI(latency: .zero))
    )
    .preferredColorScheme(.dark)
}
