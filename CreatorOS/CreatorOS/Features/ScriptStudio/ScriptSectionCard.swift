//
//  ScriptSectionCard.swift
//  CreatorOS
//
//  One section of a script. Normal: header, text and "mark complete".
//  Focused: the text gets more room. Collapsed (another section is in
//  focus): just the header, tap it to switch focus here.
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

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            header

            if !isCollapsed {
                TextField(section.prompt, text: $text, axis: .vertical)
                    .font(Theme.Font.bodyLarge)
                    .foregroundStyle(Theme.Palette.text)
                    .lineLimit(isFocused ? 12... : 3...)
                    .accessibilityLabel("\(section.title) text")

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
            Text(section.title)
                .font(Theme.Font.h3)
                .foregroundStyle(Theme.Palette.text)
                .accessibilityAddTraits(.isHeader)
            Text("\(wordCount) \(wordCount == 1 ? "word" : "words")")
                .font(Theme.Font.mono)
                .foregroundStyle(Theme.Palette.textMuted)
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
