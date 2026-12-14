//
//  VersionHistorySheet.swift
//  CreatorOS
//
//  Every saved version of this script on this iPhone, newest first. Tap
//  one to read it; Restore puts it back (the current text is kept as a
//  version first, so restoring can be undone the same way).
//

import SwiftUI

struct VersionHistorySheet: View {
    let editor: ScriptEditorModel
    @State private var versions: [ScriptVersion]?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if let versions {
                    if versions.isEmpty {
                        EmptyStateView(
                            systemImage: "clock.arrow.circlepath",
                            title: "No versions yet",
                            message: "Every time the script saves, a version is kept here on this iPhone, newest \(ScriptVersionStore.keepNewest). Come back after an edit to see one."
                        )
                        .listRowBackground(Color.clear)
                    } else {
                        Section {
                            ForEach(versions) { version in
                                NavigationLink(value: version) {
                                    VersionRow(version: version)
                                }
                            }
                        } footer: {
                            Text("Kept on this iPhone only, newest \(ScriptVersionStore.keepNewest).")
                        }
                    }
                } else {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .listRowBackground(Color.clear)
                        .accessibilityLabel("Loading versions")
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.Palette.background)
            .navigationTitle("Version History")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: ScriptVersion.self) { version in
                VersionPreview(version: version) {
                    Task {
                        await editor.restore(version)
                        Haptics.success()
                        dismiss()
                    }
                }
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .task { versions = await editor.versions.versions(of: editor.draft.id) }
        }
    }
}

private struct VersionRow: View {
    let version: ScriptVersion

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            Text(version.savedAt, format: .relative(presentation: .named))
                .font(Theme.Font.body.weight(.medium))
                .foregroundStyle(Theme.Palette.text)
            Text("\(version.script.totalWordCount) words · \(version.savedAt.formatted(date: .abbreviated, time: .shortened))")
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.textMuted)
            if !version.preview.isEmpty {
                Text(version.preview)
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .lineLimit(2)
            }
        }
        .padding(.vertical, Theme.Space.xs)
        .accessibilityElement(children: .combine)
    }
}

/// One version, read-only, with Restore.
private struct VersionPreview: View {
    let version: ScriptVersion
    let onRestore: () -> Void
    @State private var isConfirming = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.base) {
                Text(version.script.title)
                    .font(Theme.Font.h2)
                    .foregroundStyle(Theme.Palette.text)
                Text("Saved \(version.savedAt.formatted(date: .abbreviated, time: .shortened)) · \(version.script.totalWordCount) words")
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
                ForEach(ScriptSection.allCases) { section in
                    VStack(alignment: .leading, spacing: Theme.Space.sm) {
                        Text(section.title)
                            .font(Theme.Font.h3)
                            .foregroundStyle(Theme.Palette.text)
                            .accessibilityAddTraits(.isHeader)
                        let text = version.script[keyPath: section.text]
                        Text(text.isEmpty ? "Empty" : text)
                            .font(Theme.Font.bodyLarge)
                            .foregroundStyle(text.isEmpty ? Theme.Palette.textMuted : Theme.Palette.text)
                            .textSelection(.enabled)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .cardSurface()
                }
            }
            .padding(Theme.Space.base)
        }
        .background(Theme.Palette.background)
        .safeAreaInset(edge: .bottom) {
            Button {
                isConfirming = true
            } label: {
                Text("Restore This Version").frame(maxWidth: .infinity)
            }
            .buttonStyle(.creatorPrimary)
            .padding(Theme.Space.base)
            .background(Theme.Palette.background)
        }
        .navigationTitle("Version")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Restore this version?", isPresented: $isConfirming, titleVisibility: .visible) {
            Button("Restore", action: onRestore)
        } message: {
            Text("Your script as it is now is kept as a version first, so you can switch back.")
        }
    }
}

#Preview("Version history") {
    @Previewable @State var editor: ScriptEditorModel = {
        let folder = URL.temporaryDirectory.appending(path: "versions-preview")
        try? FileManager.default.removeItem(at: folder)
        let store = ScriptVersionStore(folder: folder)
        return ScriptEditorModel(script: SampleData.scripts[0], api: MockCreatorAPI(latency: .zero), versions: store, onSaved: { _ in })
    }()
    VersionHistorySheet(editor: editor)
        .task {
            var older = SampleData.scripts[0]
            older.hook = "An earlier hook."
            await editor.versions.record(older, at: .now.addingTimeInterval(-7_200))
            await editor.versions.record(SampleData.scripts[0], at: .now.addingTimeInterval(-600))
        }
        .preferredColorScheme(.dark)
}

#Preview("Version history, empty") {
    VersionHistorySheet(editor: ScriptEditorModel(
        script: SampleData.scripts[0],
        api: MockCreatorAPI(latency: .zero),
        versions: ScriptVersionStore(folder: URL.temporaryDirectory.appending(path: "versions-empty")),
        onSaved: { _ in }
    ))
    .preferredColorScheme(.dark)
}
