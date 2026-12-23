//
//  QuickIdeaSheet.swift
//  CreatorOS
//
//  Growth's "Start an Idea": one line, saved to Idea Lab.
//

import SwiftUI

struct QuickIdeaSheet: View {
    /// Saves the title; false when it didn't save.
    let onSave: (String) async -> Bool
    /// Why the save failed, read once after a false.
    var failureMessage: () -> String? = { nil }
    var placeholder = "What's the video?"
    var footer = "Saved to Idea Lab. While a style is working, a similar next video is worth a try."

    @State private var title = ""
    @State private var isSaving = false
    @State private var error: String?
    @FocusState private var isFocused: Bool
    @Environment(\.dismiss) private var dismiss

    private var isBlank: Bool { title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(placeholder, text: $title, axis: .vertical)
                        .font(Theme.Font.writing)
                        .lineLimit(1...4)
                        .focused($isFocused)
                } footer: {
                    Text(footer)
                }
                if let error {
                    Section {
                        Text(error)
                            .font(Theme.Font.caption)
                            .foregroundStyle(Theme.Palette.danger)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .studioSheet(.half)
            .navigationTitle("New Idea")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if isSaving {
                        ProgressView().accessibilityLabel("Saving")
                    } else {
                        Button("Save", action: save)
                            .disabled(isBlank)
                    }
                }
            }
            .onAppear { isFocused = true }
        }
    }

    private func save() {
        isSaving = true
        error = nil
        Task {
            if await onSave(title) {
                dismiss()
            } else {
                error = failureMessage() ?? "The idea didn't save. Try again."
            }
            isSaving = false
        }
    }
}

#Preview("Quick idea") {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            QuickIdeaSheet(onSave: { _ in true })
        }
        .preferredColorScheme(.dark)
}
