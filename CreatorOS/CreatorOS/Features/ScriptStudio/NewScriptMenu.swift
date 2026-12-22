//
//  NewScriptMenu.swift
//  CreatorOS
//
//  The Scripts tab's + button: start a script from an idea (it joins the
//  idea's card and room) or a blank one. Either opens the editor with the
//  cursor in the hook.
//

import SwiftUI

/// The + in the Scripts tab's top bar.
struct NewScriptMenu: View {
    let isStarting: Bool
    let onFromIdea: () -> Void
    let onBlank: () -> Void

    var body: some View {
        Menu {
            Button("From an Idea", systemImage: "lightbulb", action: onFromIdea)
            Button("Blank Script", systemImage: "doc", action: onBlank)
        } label: {
            Image(systemName: "plus")
                .frame(minWidth: Theme.Size.minTapTarget, minHeight: Theme.Size.minTapTarget)
        }
        .disabled(isStarting)
        .accessibilityLabel("New Script")
    }
}

/// Ideas without a script yet. Tapping one starts its script.
struct IdeaPickerSheet: View {
    let ideas: [Idea]
    let onPick: (Idea) -> Void
    let onBlank: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if ideas.isEmpty {
                    EmptyStateView(
                        systemImage: "lightbulb",
                        title: "Every idea has a script",
                        message: "Save a new idea in Idea Lab and you can start its script here, or start a blank script now.",
                        actionTitle: "Blank Script",
                        action: {
                            dismiss()
                            onBlank()
                        }
                    )
                    .listRowBackground(Color.clear)
                } else {
                    Section {
                        ForEach(ideas) { idea in
                            Button {
                                dismiss()
                                onPick(idea)
                            } label: {
                                Text(idea.title)
                                    .font(Theme.Font.bodyLarge)
                                    .foregroundStyle(Theme.Palette.text)
                                    .frame(maxWidth: .infinity, minHeight: Theme.Size.minTapTarget, alignment: .leading)
                                    .contentShape(Rectangle())
                            }
                            .accessibilityHint("Starts this idea's script and links it to its card and room")
                        }
                    } footer: {
                        Text("Ideas that don't have a script yet.")
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.Palette.background)
            .navigationTitle("Start a Script")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

#Preview("Pick an idea") {
    IdeaPickerSheet(ideas: SampleData.ideas, onPick: { _ in }, onBlank: {})
        .preferredColorScheme(.dark)
}

#Preview("Every idea has a script") {
    IdeaPickerSheet(ideas: [], onPick: { _ in }, onBlank: {})
        .preferredColorScheme(.dark)
}
