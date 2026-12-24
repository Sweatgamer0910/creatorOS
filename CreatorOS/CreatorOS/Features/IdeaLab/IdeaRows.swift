//
//  IdeaRows.swift
//  CreatorOS
//
//  The capture bar along the bottom of Ideas, and the idea row.
//

import SwiftUI

/// Type, press Return, it's saved, and the cursor stays for the next one.
/// A pasted link shows as a chip and goes to the video's research notes;
/// the words are the title.
struct CaptureBar: View {
    @Binding var text: String
    let link: URL?
    let isSaving: Bool
    var isFocused: FocusState<Bool>.Binding
    /// Called as the text changes, to take a pasted link out of it.
    let onTextChange: () -> Void
    let onRemoveLink: () -> Void
    let onSubmit: () -> Void

    private var isBlank: Bool {
        text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            if let link {
                CaptureLinkChip(link: link, onRemove: onRemoveLink)
                    .transition(.opacity)
            }
            HStack(spacing: Theme.Space.sm) {
                TextField(link == nil ? "Capture a video idea" : "Name the idea for this link", text: $text)
                    .font(Theme.Font.bodyLarge)
                    .foregroundStyle(Theme.Palette.text)
                    .submitLabel(.return)
                    .focused(isFocused)
                    .onSubmit {
                        // Submitting ends editing; take the cursor straight
                        // back so the keyboard stays for the next idea.
                        isFocused.wrappedValue = true
                        onSubmit()
                    }
                    .onChange(of: text) { onTextChange() }
                    .accessibilityLabel("New idea")
                    .accessibilityHint("Press Return to save. Paste a link to keep it as research.")

                Button(action: onSubmit) {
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
        .padding(.leading, Theme.Space.base)
        .padding(.trailing, Theme.Space.xs)
        .padding(.vertical, Theme.Space.xs)
        .background(RoundedRectangle(cornerRadius: Theme.Radius.lg).fill(Theme.Palette.surfaceRaised))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.lg).strokeBorder(Theme.Palette.border, lineWidth: Theme.Stroke.hairline))
        .padding(.horizontal, Theme.Space.base)
        .padding(.vertical, Theme.Space.sm)
    }
}

/// "youtube.com ✕": the link that will be saved as research.
private struct CaptureLinkChip: View {
    let link: URL
    let onRemove: () -> Void

    var body: some View {
        HStack(spacing: Theme.Space.xs) {
            Image(systemName: "link")
                .accessibilityHidden(true)
            Text(CaptureText.label(for: link))
                .lineLimit(1)
            Button(action: onRemove) {
                Image(systemName: "xmark.circle.fill")
                    .frame(minWidth: Theme.Size.minTapTarget, minHeight: Theme.Size.minTapTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Remove the link")
        }
        .font(Theme.Font.caption)
        .foregroundStyle(Theme.Palette.textMuted)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Research link: \(CaptureText.label(for: link))")
    }
}

/// An idea in the list: the title, one line of notes, series and episode,
/// and a compact Stage Track once the video has moved past Idea.
struct IdeaRow: View {
    let item: IdeaBoard.Item
    /// The series screen already says which series; it shows "Ep 3" only.
    var showsSeries = true
    /// The series screen shows every episode's track, Idea included.
    var alwaysShowsTrack = false

    private var seriesText: String? {
        if showsSeries { return item.seriesLabel }
        return item.idea.episodeNumber.map { "Ep \($0)" }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            Text(item.idea.title)
                .font(Theme.Font.bodyLarge)
                .foregroundStyle(Theme.Palette.text)
                .multilineTextAlignment(.leading)
            if let notes = item.notesLine {
                Text(notes)
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .lineLimit(1)
            }
            if let seriesText {
                Text(seriesText)
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
            }
            if alwaysShowsTrack || item.stage != .idea {
                StageTrack(stage: item.stage, size: .compact)
                    .padding(.top, Theme.Space.xs)
            }
            PendingSyncBadge(kind: .idea, id: item.idea.id)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, Theme.Space.xs)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityValue(item.stage == .idea ? "Not started" : "Stage: \(item.stage.label)")
        .accessibilityHint("Opens its video room")
    }
}

#Preview("Rows") {
    @Previewable @State var text = ""
    @Previewable @FocusState var focused: Bool
    let board = IdeaBoard(
        ideas: SampleData.ideas, series: SampleData.series,
        cards: [ContentItem(id: "c1", title: "c1", status: .filming, dueDate: nil, ideaId: "i1", scriptId: nil)],
        rooms: []
    )
    List {
        ForEach(board.items) { IdeaRow(item: $0) }
    }
    .scrollContentBackground(.hidden)
    .background(Theme.Palette.background)
    .safeAreaInset(edge: .bottom) {
        CaptureBar(
            text: $text, link: URL(string: "https://www.youtube.com/watch?v=abc"), isSaving: false,
            isFocused: $focused, onTextChange: {}, onRemoveLink: {}, onSubmit: {}
        )
    }
    .preferredColorScheme(.dark)
}
