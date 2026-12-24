//
//  ScriptEditorChrome.swift
//  CreatorOS
//
//  Everything around the script page that isn't the writing: the Tools
//  menu (with Text Style), the word count with what's behind it, the
//  keyboard bar, and the save notice.
//

import SwiftUI

/// The sheets in the Tools menu.
enum ScriptTool: String, Identifiable {
    case outline, style, versions
    var id: Self { self }
}

/// Every script tool, plus how the page is set. Each works without AI;
/// Match My Style and the Writer's rewrites add to that when Apple
/// Intelligence is ready.
struct ScriptToolsMenu: View {
    @Binding var showsFlags: Bool
    @Binding var textStyle: ScriptPage.TextStyle
    let open: (ScriptTool) -> Void

    var body: some View {
        Menu {
            Button("Beat Outline", systemImage: "list.bullet.indent") { open(.outline) }
            Toggle(isOn: $showsFlags) {
                Label("Flag Generic Lines", systemImage: "flag")
            }
            Button("Match My Style", systemImage: "person.text.rectangle") { open(.style) }
            Divider()
            Picker(selection: $textStyle) {
                ForEach(ScriptPage.TextStyle.allCases) { Text($0.label).tag($0) }
            } label: {
                Label("Text Style", systemImage: "textformat")
            }
            .pickerStyle(.menu)
            Button("Version History", systemImage: "clock.arrow.circlepath") { open(.versions) }
        } label: {
            Label("Tools", systemImage: "wand.and.stars")
        }
        .accessibilityLabel("Script tools")
    }
}

/// "1,240 words", and behind it the length, the read time and how that's
/// estimated, and how many sections are complete.
struct WordCountMenu: View {
    let script: Script

    var body: some View {
        let words = script.totalWordCount
        Menu {
            Section("Estimate at 150 words per minute") {
                Text("\(words) \(words == 1 ? "word" : "words")")
                Text(script.readTimeLabel)
            }
            Section {
                Text("\(script.completedSectionCount) of \(ScriptSection.allCases.count) sections complete")
            }
        } label: {
            Text("\(words.formatted()) \(words == 1 ? "word" : "words")")
                .font(Theme.Font.mono)
                .monospacedDigit()
                .contentTransition(.numericText(value: Double(words)))
                .fixedSize()
        }
        .accessibilityLabel("\(words) words")
        .accessibilityValue(script.readTimeAccessibilityLabel)
        .accessibilityHint("Shows the length, read time and sections complete")
    }
}

// MARK: - Keyboard bar

/// Above the keyboard: previous and next section, Undo, Redo, Tools, Done.
struct KeyboardBar: View {
    let field: FocusState<PageField?>.Binding
    @Binding var showsFlags: Bool
    @Binding var textStyle: ScriptPage.TextStyle
    let onMove: (PageField) -> Void
    let onOpen: (ScriptTool) -> Void

    /// Title, then each section, in page order.
    private static let order: [PageField] = [.title] + ScriptSection.allCases.map { .section($0) }

    private var index: Int? { field.wrappedValue.flatMap { Self.order.firstIndex(of: $0) } }
    private var previous: PageField? { index.flatMap { $0 > 0 ? Self.order[$0 - 1] : nil } }
    private var next: PageField? { index.flatMap { $0 + 1 < Self.order.count ? Self.order[$0 + 1] : nil } }

    var body: some View {
        Button("Previous Section", systemImage: "chevron.up") { previous.map(onMove) }
            .disabled(previous == nil)
            .accessibilityLabel(Self.label(for: previous, direction: "Previous"))
        Button("Next Section", systemImage: "chevron.down") { next.map(onMove) }
            .disabled(next == nil)
            .accessibilityLabel(Self.label(for: next, direction: "Next"))
        Button("Undo", systemImage: "arrow.uturn.backward") { TextUndo.undo() }
        Button("Redo", systemImage: "arrow.uturn.forward") { TextUndo.redo() }
        Spacer()
        ScriptToolsMenu(showsFlags: $showsFlags, textStyle: $textStyle, open: onOpen)
        Button("Done") { field.wrappedValue = nil }
            .fontWeight(.semibold)
    }

    private static func label(for target: PageField?, direction: String) -> String {
        switch target {
        case .title: "\(direction): title"
        case .section(let section): "\(direction) section: \(section.title)"
        case nil: "\(direction) section"
        }
    }
}

// MARK: - Save notice

/// Shown only when saving needs attention, or for a moment after a save
/// that wasn't mid-typing.
struct SaveNoticeView: View {
    let notice: ScriptPage.SaveNotice
    let onRetry: () -> Void

    static func text(for notice: ScriptPage.SaveNotice) -> String {
        switch notice {
        case .saved: "Saved"
        case .needsTitle: "Add a title to save"
        case .failed: "Couldn't save"
        }
    }

    var body: some View {
        HStack(spacing: Theme.Space.sm) {
            switch notice {
            case .saved:
                Label(Self.text(for: notice), systemImage: "checkmark")
                    .foregroundStyle(Theme.Palette.textMuted)
            case .needsTitle:
                Label(Self.text(for: notice), systemImage: "exclamationmark.circle")
                    .foregroundStyle(Theme.Palette.danger)
            case .failed(let message):
                Label(Self.text(for: notice), systemImage: "exclamationmark.triangle")
                    .foregroundStyle(Theme.Palette.danger)
                    .accessibilityHint(message)
                Button("Retry", action: onRetry)
                    .fontWeight(.semibold)
                    .frame(minHeight: Theme.Size.minTapTarget)
                    .accessibilityHint("Tries saving the last change again")
            }
        }
        .font(Theme.Font.caption)
        .padding(.horizontal, Theme.Space.base)
        .frame(minHeight: Theme.Size.minTapTarget)
        .studioGlass(in: Capsule())
        .accessibilityElement(children: .contain)
    }
}

#Preview("Save notices") {
    VStack(spacing: Theme.Space.base) {
        SaveNoticeView(notice: .saved, onRetry: {})
        SaveNoticeView(notice: .needsTitle, onRetry: {})
        SaveNoticeView(notice: .failed("You're offline."), onRetry: {})
        WordCountMenu(script: SampleData.scripts[0])
    }
    .padding(Theme.Space.base)
    .background(Theme.Palette.background)
    .preferredColorScheme(.dark)
}
