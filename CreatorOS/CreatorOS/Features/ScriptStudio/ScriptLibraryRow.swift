//
//  ScriptLibraryRow.swift
//  CreatorOS
//
//  A row in the Scripts library: the title, the hook's first line in the
//  creator's own voice (New York), a compact Stage Track, the read-time
//  estimate and when it was last edited. While searching, the matching line
//  takes the hook's place, with the match picked out. Also the smaller
//  ScriptRow and SectionProgress used by the Video Room and the editor.
//

import SwiftUI

struct ScriptLibraryRow: View {
    let item: ScriptLibrary.Item
    /// Where the search matched; nil when not searching.
    var match: ScriptLibrary.Match?
    var query = ""
    @Environment(\.localStore) private var store

    private var script: Script { item.script }
    private var isPending: Bool { store?.isPending(.script, id: script.id) == true }
    private var hookLine: String? { ScriptLibrary.firstLine(of: script.hook) }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            Text(script.title)
                .font(Theme.Font.bodyLarge.weight(.medium))
                .foregroundStyle(Theme.Palette.text)
            if let section = match?.section, let excerpt = match?.excerpt {
                matchLine(section: section, excerpt: excerpt)
            } else if let hookLine {
                Text(hookLine)
                    .font(Theme.Font.writing)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .lineLimit(2)
            }
            StageTrack(stage: item.stage, size: .compact)
            Text("\(script.readTimeLabel) · Edited \(script.updatedAt, format: .relative(presentation: .named))")
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.textMuted)
            if isPending {
                WaitingToSyncLabel()
            }
        }
        .padding(.vertical, Theme.Space.xs)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    /// "Body" and the line, with the matched words in full text color.
    private func matchLine(section: ScriptSection, excerpt: String) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            Text(section.title)
                .font(Theme.Font.caption.weight(.semibold))
                .foregroundStyle(Theme.Palette.textMuted)
            Text(highlighted(excerpt))
                .font(Theme.Font.writing)
                .lineLimit(3)
        }
    }

    private func highlighted(_ excerpt: String) -> AttributedString {
        var text = AttributedString(excerpt)
        text.foregroundColor = Theme.Palette.textMuted
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if !needle.isEmpty,
           let range = text.range(of: needle, options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive]) {
            text[range].foregroundColor = Theme.Palette.text
            text[range].inlinePresentationIntent = .stronglyEmphasized
        }
        return text
    }

    private var accessibilityText: String {
        var parts = [script.title]
        if let section = match?.section, let excerpt = match?.excerpt {
            parts.append("Matches in \(section.title): \(excerpt)")
        } else if let hookLine {
            parts.append("Hook: \(hookLine)")
        }
        parts.append("Stage: \(item.stage.label)")
        parts.append(script.readTimeAccessibilityLabel)
        parts.append("Edited \(script.updatedAt.formatted(.relative(presentation: .named)))")
        if isPending { parts.append("Waiting to sync") }
        return parts.joined(separator: ". ")
    }
}

// MARK: - Smaller rows (Video Room, editor)

/// Title, section progress and the read-time estimate.
struct ScriptRow: View {
    let script: Script
    @Environment(\.localStore) private var store

    private var isPending: Bool { store?.isPending(.script, id: script.id) == true }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            Text(script.title)
                .font(Theme.Font.bodyLarge)
                .foregroundStyle(Theme.Palette.text)

            HStack(spacing: Theme.Space.sm) {
                SectionProgress(script: script)
                Text("\(script.completedSectionCount)/\(ScriptSection.allCases.count)")
                    .font(Theme.Font.mono)
                    .foregroundStyle(Theme.Palette.textMuted)
                Text("·")
                    .foregroundStyle(Theme.Palette.textMuted)
                Text(script.readTimeLabel)
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
            }
            if isPending {
                WaitingToSyncLabel()
            }
        }
        .padding(.vertical, Theme.Space.xs)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            "\(script.title). \(script.completedSectionCount) of \(ScriptSection.allCases.count) sections complete. \(script.readTimeAccessibilityLabel).\(isPending ? " Waiting to sync." : "")"
        )
    }
}

/// Four small bars, one per section, filled teal when complete.
struct SectionProgress: View {
    let script: Script

    var body: some View {
        HStack(spacing: Theme.Space.xs) {
            ForEach(ScriptSection.allCases) { section in
                Capsule()
                    .fill(script[keyPath: section.isComplete] ? Theme.Palette.teal : Theme.Palette.border)
                    .frame(width: Theme.Space.md, height: Theme.Space.xs)
            }
        }
        .accessibilityHidden(true)
    }
}

#Preview("Library rows") {
    let library = ScriptLibrary(scripts: SampleData.scripts, cards: SampleData.pipeline, rooms: SampleData.rooms)
    List {
        ForEach(library.items) { item in
            ScriptLibraryRow(item: item)
        }
        if let item = library.items.first {
            ScriptLibraryRow(item: item, match: library.match(for: item.id, query: "the"), query: "the")
        }
    }
    .scrollContentBackground(.hidden)
    .background(Theme.Palette.background)
    .preferredColorScheme(.dark)
}
