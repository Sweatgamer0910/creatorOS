//
//  ScriptSectionCard.swift
//  CreatorOS
//
//  One section of a script. Normal: header, text and "mark complete".
//  Focused: the text gets more room. Collapsed (another section is in
//  focus): just the header, tap it to switch focus here. On iOS 18 and
//  later it reports selected text, for "Tighten this".
//

import SwiftUI

struct ScriptSectionCard: View {
    let section: ScriptSection
    @Binding var text: String
    @Binding var isComplete: Bool
    let wordCount: Int
    let isFocused: Bool
    let isCollapsed: Bool
    let onToggleFocus: () -> Void
    /// Called with the selected text (trimmed), or nil when nothing is.
    var onSelectionChange: (String?) -> Void = { _ in }
    /// Puts the cursor in this section when it appears (a script that was
    /// just started opens ready to write its hook).
    var startsEditing = false

    @FocusState private var isEditing: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            header

            if !isCollapsed {
                Group {
                    if #available(iOS 18, *) {
                        SelectableSectionField(prompt: section.prompt, text: $text, onSelectionChange: onSelectionChange)
                    } else {
                        TextField(section.prompt, text: $text, axis: .vertical)
                    }
                }
                .font(Theme.Font.bodyLarge)
                .foregroundStyle(Theme.Palette.text)
                .lineLimit(isFocused ? 12... : 3...)
                .focused($isEditing)
                .accessibilityLabel("\(section.title) text")
                .task {
                    if startsEditing { isEditing = true }
                }

                Toggle("Mark complete", isOn: $isComplete)
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Palette.textMuted)
            }
        }
        .cardSurface()
        .sensoryFeedback(trigger: isComplete) { _, nowComplete in
            nowComplete ? .success : .selection
        }
    }

    private var header: some View {
        HStack(spacing: Theme.Space.sm) {
            if isComplete {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(Theme.Palette.teal)
                    .accessibilityHidden(true)
            }
            // The count drops under the title at accessibility sizes, so
            // the title keeps the width it needs.
            AdaptiveHStack(spacing: Theme.Space.sm) {
                Text(section.title)
                    .font(Theme.Font.h3)
                    .foregroundStyle(Theme.Palette.text)
                    .accessibilityAddTraits(.isHeader)
                Text("\(wordCount) \(wordCount == 1 ? "word" : "words")")
                    .font(Theme.Font.mono)
                    .foregroundStyle(Theme.Palette.textMuted)
            }
            Spacer(minLength: Theme.Space.sm)
            Button(action: onToggleFocus) {
                Image(systemName: isFocused
                    ? "arrow.down.right.and.arrow.up.left"
                    : "arrow.up.left.and.arrow.down.right")
                    .frame(minWidth: Theme.Size.minTapTarget, minHeight: Theme.Size.minTapTarget)
            }
            .foregroundStyle(Theme.Palette.textMuted)
            .accessibilityLabel(isFocused ? "Show all sections" : "Focus on \(section.title)")
        }
        // A collapsed card is one big target that brings it into focus.
        .contentShape(Rectangle())
        .onTapGesture {
            if isCollapsed { onToggleFocus() }
        }
        .accessibilityElement(children: .contain)
        .accessibilityValue(isComplete ? "Complete" : "")
    }
}

/// The section's text field, reporting what's selected in it.
@available(iOS 18, *)
private struct SelectableSectionField: View {
    let prompt: String
    @Binding var text: String
    let onSelectionChange: (String?) -> Void
    @State private var selection: TextSelection?

    var body: some View {
        TextField(text: $text, selection: $selection, prompt: Text(prompt), axis: .vertical) {
            Text(prompt)
        }
        .onChange(of: selection) {
            onSelectionChange(selectedText)
        }
    }

    /// Nil for an insertion point, several ranges, or an empty selection.
    private var selectedText: String? {
        guard let selection, case .selection(let range) = selection.indices,
              !range.isEmpty, range.lowerBound >= text.startIndex, range.upperBound <= text.endIndex else { return nil }
        let selected = text[range].trimmingCharacters(in: .whitespacesAndNewlines)
        return selected.isEmpty ? nil : selected
    }
}

#Preview("Section states") {
    @Previewable @State var text = SampleData.scripts[0].hook
    @Previewable @State var complete = true
    ScrollView {
        VStack(spacing: Theme.Space.base) {
            ScriptSectionCard(
                section: .hook, text: $text, isComplete: $complete,
                wordCount: Script.wordCount(of: text),
                isFocused: false, isCollapsed: false, onToggleFocus: {}
            )
            ScriptSectionCard(
                section: .intro, text: .constant(""), isComplete: .constant(false),
                wordCount: 0, isFocused: false, isCollapsed: true, onToggleFocus: {}
            )
        }
        .padding(Theme.Space.base)
    }
    .background(Theme.Palette.background)
    .preferredColorScheme(.dark)
}
