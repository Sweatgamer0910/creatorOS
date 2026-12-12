//
//  IdeaRows.swift
//  CreatorOS
//
//  The quick-capture field and the idea row used by IdeaLabView.
//

import SwiftUI

/// One line at the top of the list: type, press Return, it's saved.
struct QuickCaptureField: View {
    @Binding var text: String
    let isSaving: Bool
    var isFocused: FocusState<Bool>.Binding
    let onSubmit: () -> Void

    private var isBlank: Bool {
        text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        HStack(spacing: Theme.Space.sm) {
            TextField("Capture a video idea", text: $text)
                .font(Theme.Font.bodyLarge)
                .foregroundStyle(Theme.Palette.text)
                .submitLabel(.done)
                .focused(isFocused)
                .onSubmit(onSubmit)

            Button {
                onSubmit()
            } label: {
                Group {
                    if isSaving {
                        ProgressView()
                    } else {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(Theme.Font.h2)
                            .foregroundStyle(isBlank ? Theme.Palette.textMuted : Theme.Palette.accent)
                    }
                }
                .frame(minWidth: Theme.Size.minTapTarget, minHeight: Theme.Size.minTapTarget)
            }
            .buttonStyle(.borderless)
            .disabled(isBlank || isSaving)
            .accessibilityLabel("Save idea")
        }
    }
}

/// An idea in the list: series and episode (if any), title, notes preview.
struct IdeaRow: View {
    let idea: Idea
    let seriesLabel: String?

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            if let seriesLabel {
                Text(seriesLabel.uppercased())
                    .font(Theme.Font.eyebrow)
                    .tracking(1)
                    .foregroundStyle(Theme.Palette.textMuted)
            }
            Text(idea.title)
                .font(Theme.Font.bodyLarge)
                .foregroundStyle(Theme.Palette.text)
                .multilineTextAlignment(.leading)
            if let notes = idea.notes, !notes.isEmpty {
                Text(notes)
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
            PendingSyncBadge(kind: .idea, id: idea.id)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, Theme.Space.xs)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens the idea to edit")
    }
}

#Preview("Rows") {
    @Previewable @State var text = ""
    @Previewable @FocusState var focused: Bool
    List {
        QuickCaptureField(text: $text, isSaving: false, isFocused: $focused, onSubmit: {})
        IdeaRow(idea: SampleData.ideas[0], seriesLabel: "30-Day Challenges · Ep 1")
        IdeaRow(idea: SampleData.ideas[1], seriesLabel: nil)
    }
    .scrollContentBackground(.hidden)
    .background(Theme.Palette.background)
    .preferredColorScheme(.dark)
}
