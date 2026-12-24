//
//  ScriptPageSection.swift
//  CreatorOS
//
//  One section on the script page: a small heading carrying the word
//  count, the focus toggle and a completion circle, then the creator's
//  text, set in their chosen style with room between lines. No card.
//  Collapsed (another section is in focus): only the heading; tap it to
//  focus here. On iOS 18 and later the text reports what's selected, for
//  "Tighten this".
//

import SwiftUI

/// Where the cursor can be on the page.
nonisolated enum PageField: Hashable {
    case title
    case section(ScriptSection)
}

struct ScriptPageSection: View {
    let section: ScriptSection
    @Binding var text: String
    @Binding var isComplete: Bool
    let wordCount: Int
    let isFocused: Bool
    let isCollapsed: Bool
    /// True while the creator types: the heading steps back.
    var isQuiet = false
    var textStyle: ScriptPage.TextStyle = .serif
    let field: FocusState<PageField?>.Binding
    let onToggleFocus: () -> Void
    /// Called with the selected text (trimmed), or nil when nothing is.
    var onSelectionChange: (String?) -> Void = { _ in }
    /// Called on each keystroke, before the text reaches the model.
    var onTyped: () -> Void = {}

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            ScriptPageHeading(
                section: section, isComplete: $isComplete, wordCount: wordCount,
                isFocused: isFocused, isCollapsed: isCollapsed, onToggleFocus: onToggleFocus
            )
            .opacity(isQuiet ? Theme.Page.quietOpacity(reduceTransparency: reduceTransparency) : 1)

            if !isCollapsed {
                SectionText(
                    section: section, text: $text, textStyle: textStyle, field: field,
                    onTyped: onTyped, onSelectionChange: onSelectionChange
                )
            }
        }
        .sensoryFeedback(trigger: isComplete) { _, nowComplete in
            nowComplete ? .success : nil
        }
    }
}

/// The section's text. It keeps its own copy while the creator types and
/// hands it to the script once typing settles (or the cursor leaves), so a
/// fast typist only redraws this text, never the whole page, and the editor
/// is never handed back an older copy of what they just typed. Changes from
/// elsewhere (an accepted proposal, a restored version) come in as usual.
private struct SectionText: View {
    let section: ScriptSection
    @Binding var text: String
    let textStyle: ScriptPage.TextStyle
    let field: FocusState<PageField?>.Binding
    let onTyped: () -> Void
    let onSelectionChange: (String?) -> Void

    @State private var local: String
    /// The last text handed to the script, to tell our own changes coming
    /// back from changes made elsewhere.
    @State private var sent: String
    @ScaledMetric(relativeTo: .body) private var lineSpacing = Theme.Page.lineSpacing

    init(
        section: ScriptSection, text: Binding<String>, textStyle: ScriptPage.TextStyle,
        field: FocusState<PageField?>.Binding, onTyped: @escaping () -> Void,
        onSelectionChange: @escaping (String?) -> Void
    ) {
        self.section = section
        self._text = text
        self.textStyle = textStyle
        self.field = field
        self.onTyped = onTyped
        self.onSelectionChange = onSelectionChange
        self._local = State(initialValue: text.wrappedValue)
        self._sent = State(initialValue: text.wrappedValue)
    }

    private var isEditing: Bool { field.wrappedValue == .section(section) }

    var body: some View {
        Group {
            if #available(iOS 18, *) {
                SelectableSectionEditor(text: $local) { selected in
                    // "Tighten this" works on the script, so it gets the
                    // latest text first.
                    if selected != nil { send() }
                    onSelectionChange(selected)
                }
            } else {
                TextEditor(text: $local)
            }
        }
        // Not scrollable itself: it grows with the text, so Return on the
        // last line never scrolls the text inside it, and the page keeps the
        // cursor in view.
        .scrollDisabled(true)
        .scrollContentBackground(.hidden)
        .font(textStyle.font)
        .lineSpacing(lineSpacing)
        .foregroundStyle(Theme.Palette.text)
        .frame(maxWidth: .infinity, minHeight: Theme.Size.minTapTarget, alignment: .topLeading)
        .overlay(alignment: .topLeading) {
            if local.isEmpty {
                Text(section.prompt)
                    .font(textStyle.font)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .padding(.top, Theme.Page.editorInset.top)
                    .padding(.leading, Theme.Page.editorInset.leading)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        // The editor's own inset, given back so the text lines up with the
        // heading.
        .padding(.horizontal, -Theme.Page.editorInset.leading)
        .padding(.vertical, -Theme.Page.editorInset.top)
        .focused(field, equals: .section(section))
        .accessibilityLabel("\(section.title) text")
        .accessibilityHint(local.isEmpty ? section.prompt : "")
        .onChange(of: local) { _, now in
            guard now != sent else { return }
            onTyped()
        }
        .task(id: local) {
            // Typing settled: hand the text over.
            guard local != sent else { return }
            try? await Task.sleep(for: Theme.Motion.typingSettle)
            guard !Task.isCancelled else { return }
            send()
        }
        .onChange(of: isEditing) { if !isEditing { send() } }
        .onChange(of: text) { _, now in
            // Changed somewhere else: show it.
            guard now != sent, now != local else { return }
            sent = now
            local = now
        }
        .onDisappear { send() }
    }

    private func send() {
        guard local != sent else { return }
        sent = local
        text = local
    }
}

/// "Hook  42 words", then the focus toggle and the completion circle.
private struct ScriptPageHeading: View {
    let section: ScriptSection
    @Binding var isComplete: Bool
    let wordCount: Int
    let isFocused: Bool
    let isCollapsed: Bool
    let onToggleFocus: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: Theme.Space.xs) {
            // The count drops under the title at accessibility sizes.
            AdaptiveHStack(spacing: Theme.Space.sm) {
                Text(section.title)
                    .font(Theme.Font.body.weight(.semibold))
                    .foregroundStyle(Theme.Palette.text)
                    .accessibilityAddTraits(.isHeader)
                Text("\(wordCount) \(wordCount == 1 ? "word" : "words")")
                    .font(Theme.Font.mono)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .contentTransition(.numericText(value: Double(wordCount)))
            }
            Spacer(minLength: Theme.Space.sm)
            Button(action: onToggleFocus) {
                Image(systemName: isFocused
                    ? "arrow.down.right.and.arrow.up.left"
                    : "arrow.up.left.and.arrow.down.right")
                    .font(Theme.Font.caption)
                    .frame(minWidth: Theme.Size.minTapTarget, minHeight: Theme.Size.minTapTarget)
            }
            .foregroundStyle(Theme.Palette.textMuted)
            .accessibilityLabel(isFocused ? "Show all sections" : "Focus on \(section.title)")
            completionCircle
        }
        // A collapsed heading is one big target that brings it into focus.
        .contentShape(Rectangle())
        .onTapGesture {
            if isCollapsed { onToggleFocus() }
        }
        .accessibilityElement(children: .contain)
    }

    private var completionCircle: some View {
        Button {
            withAnimation(Theme.Motion.standard(reduceMotion: reduceMotion)) { isComplete.toggle() }
        } label: {
            Image(systemName: isComplete ? "checkmark.circle.fill" : "circle")
                .font(Theme.Font.bodyLarge)
                .foregroundStyle(isComplete ? Theme.Palette.teal : Theme.Palette.textMuted)
                .contentTransition(.symbolEffect(.replace))
                .frame(minWidth: Theme.Size.minTapTarget, minHeight: Theme.Size.minTapTarget)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(section.title) complete")
        .accessibilityValue(isComplete ? "Complete" : "Not complete")
        .accessibilityAddTraits(.isToggle)
        .accessibilityHint(isComplete ? "Marks it as still in progress" : "Marks it complete")
    }
}

/// The section's text, reporting what's selected in it.
@available(iOS 18, *)
private struct SelectableSectionEditor: View {
    @Binding var text: String
    let onSelectionChange: (String?) -> Void
    @State private var selection: TextSelection?

    var body: some View {
        TextEditor(text: $text, selection: $selection)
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

extension ScriptPage.TextStyle {
    /// The creator's words in this style.
    var font: Font {
        switch self {
        case .serif: Theme.Font.writing
        case .sans: Theme.Font.writingSans
        }
    }

    /// The script's title in this style.
    var titleFont: Font {
        switch self {
        case .serif: Theme.Font.writingTitle
        case .sans: Theme.Font.writingTitleSans
        }
    }
}

#Preview("Section states") {
    @Previewable @State var text = SampleData.scripts[0].hook
    @Previewable @State var complete = true
    @Previewable @FocusState var field: PageField?
    ScrollView {
        VStack(alignment: .leading, spacing: Theme.Page.sectionGap) {
            ScriptPageSection(
                section: .hook, text: $text, isComplete: $complete,
                wordCount: Script.wordCount(of: text),
                isFocused: false, isCollapsed: false, field: $field, onToggleFocus: {}
            )
            ScriptPageSection(
                section: .intro, text: .constant(""), isComplete: .constant(false),
                wordCount: 0, isFocused: false, isCollapsed: false, textStyle: .sans,
                field: $field, onToggleFocus: {}
            )
            ScriptPageSection(
                section: .body, text: .constant(""), isComplete: .constant(false),
                wordCount: 0, isFocused: false, isCollapsed: true, field: $field, onToggleFocus: {}
            )
        }
        .padding(.horizontal, Theme.Page.margin)
    }
    .background(Theme.Palette.background)
    .preferredColorScheme(.dark)
}
