//
//  ScriptActions.swift
//  CreatorOS
//
//  What a library row can do, in the same order in the swipe actions and
//  the context menu: Open Room, Teleprompter, Share, Duplicate, Delete.
//  Delete asks first, with the dialog on the row it deletes. Share offers
//  plain text and Markdown, plus Copy.
//

import SwiftUI
import UIKit

struct ScriptActionHandlers {
    let onTeleprompter: (Script) -> Void
    let onShare: (Script) -> Void
    let onDuplicate: (Script) -> Void
    let onDelete: (Script) -> Void
}

extension View {
    /// Swipe actions, a context menu and the delete confirmation for one row.
    func scriptActions(_ script: Script, room: VideoRoom?, handlers: ScriptActionHandlers) -> some View {
        modifier(ScriptActionsModifier(script: script, room: room, handlers: handlers))
    }
}

private struct ScriptActionsModifier: ViewModifier {
    let script: Script
    let room: VideoRoom?
    let handlers: ScriptActionHandlers
    @State private var isConfirmingDelete = false

    private var canPrompt: Bool { !script.readableSections.isEmpty }

    func body(content: Content) -> some View {
        content
            .swipeActions(edge: .leading) {
                if let room {
                    NavigationLink(value: StandupDestination.room(id: room.id, title: room.title)) {
                        Label("Room", systemImage: "door.left.hand.open")
                    }
                    .tint(Theme.Palette.surfaceRaised)
                }
                if canPrompt {
                    Button("Teleprompter", systemImage: "play.rectangle") { handlers.onTeleprompter(script) }
                        .tint(Theme.Palette.surfaceRaised)
                }
            }
            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                // Not `.destructive`: that role removes the row before the
                // creator has confirmed.
                Button("Delete", systemImage: "trash") { isConfirmingDelete = true }
                    .tint(Theme.Palette.danger)
                Button("Duplicate", systemImage: "plus.square.on.square") { handlers.onDuplicate(script) }
                    .tint(Theme.Palette.surfaceRaised)
                Button("Share", systemImage: "square.and.arrow.up") { handlers.onShare(script) }
                    .tint(Theme.Palette.surfaceRaised)
            }
            .contextMenu {
                if let room {
                    NavigationLink(value: StandupDestination.room(id: room.id, title: room.title)) {
                        Label("Open Room", systemImage: "door.left.hand.open")
                    }
                }
                if canPrompt {
                    Button("Teleprompter", systemImage: "play.rectangle") { handlers.onTeleprompter(script) }
                }
                ScriptShareMenu(script: script)
                Button("Duplicate", systemImage: "plus.square.on.square") { handlers.onDuplicate(script) }
                Divider()
                Button("Delete", systemImage: "trash", role: .destructive) { isConfirmingDelete = true }
            }
            .confirmationDialog(
                "Delete \"\(script.title)\"?",
                isPresented: $isConfirmingDelete,
                titleVisibility: .visible
            ) {
                Button("Delete Script", role: .destructive) { handlers.onDelete(script) }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text(room == nil
                     ? "Its text can't be brought back."
                     : "Its text can't be brought back. Its room and Pipeline card stay.")
            }
    }
}

// MARK: - Share

/// The context menu's Share: plain text, Markdown, or copy.
private struct ScriptShareMenu: View {
    let script: Script

    var body: some View {
        Menu {
            ShareLink(item: ScriptExport.plainText(script), preview: SharePreview(script.title)) {
                Label("Plain Text", systemImage: "doc.plaintext")
            }
            ShareLink(item: MarkdownScript(script: script), preview: SharePreview(script.title)) {
                Label("Markdown", systemImage: "text.document")
            }
            Button("Copy Text", systemImage: "doc.on.doc") { copy(script) }
        } label: {
            Label("Share", systemImage: "square.and.arrow.up")
        }
    }
}

@MainActor
private func copy(_ script: Script) {
    UIPasteboard.general.string = ScriptExport.plainText(script)
    Haptics.success()
}

/// The swipe action's Share, as a short sheet: plain text, Markdown, Copy.
struct ScriptShareSheet: View {
    let script: Script
    @State private var didCopy = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ShareLink(item: ScriptExport.plainText(script), preview: SharePreview(script.title)) {
                        Label("Share as Plain Text", systemImage: "doc.plaintext")
                    }
                    ShareLink(item: MarkdownScript(script: script), preview: SharePreview(script.title)) {
                        Label("Share as Markdown", systemImage: "text.document")
                    }
                    Button {
                        copy(script)
                        withAnimation(Theme.Motion.standard(reduceMotion: reduceMotion)) { didCopy = true }
                    } label: {
                        Label(didCopy ? "Copied" : "Copy Text", systemImage: didCopy ? "checkmark" : "doc.on.doc")
                            .contentTransition(.symbolEffect(.replace))
                    }
                } footer: {
                    Text("The title and the written sections, and nothing else.")
                }
                .listRowBackground(Theme.Palette.surface)
            }
            .foregroundStyle(Theme.Palette.text)
            .scrollContentBackground(.hidden)
            .navigationTitle(script.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .studioSheet(.half)
        }
    }
}

#Preview("Share sheet") {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            ScriptShareSheet(script: SampleData.scripts[0])
        }
        .preferredColorScheme(.dark)
}
