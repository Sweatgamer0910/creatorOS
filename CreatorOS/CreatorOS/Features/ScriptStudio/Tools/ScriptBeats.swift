//
//  ScriptBeats.swift
//  CreatorOS
//
//  The beat outline: every paragraph of the script is one beat, under the
//  section it sits in. Reordering beats in the outline (within a section or
//  across sections) rewrites the script's text in code. Nothing is added,
//  dropped or reworded: the same paragraphs, in a new order.
//

import Foundation

nonisolated struct OutlineBeat: Identifiable, Hashable, Sendable {
    /// The paragraph's text plus how many identical paragraphs came before
    /// it, so the id survives a move (and duplicates stay distinct).
    let id: String
    let section: ScriptSection
    let text: String

    var wordCount: Int { Script.wordCount(of: text) }

    /// The beat's first sentence, shortened to a few words, for the outline.
    var summary: String {
        var first = text
        text.enumerateSubstrings(in: text.startIndex..., options: .bySentences) { sentence, _, _, stop in
            if let sentence { first = sentence }
            stop = true
        }
        let words = first.split(whereSeparator: \.isWhitespace)
        let limit = ScriptBeats.summaryWords
        let short = words.prefix(limit).joined(separator: " ")
        return words.count > limit ? short + "…" : short.trimmingCharacters(in: .whitespaces)
    }
}

nonisolated enum ScriptBeats {

    static let summaryWords = 10

    /// One row of the outline: a section header (fixed in place) or a beat.
    enum Row: Identifiable, Hashable, Sendable {
        case header(ScriptSection)
        case beat(OutlineBeat)

        var id: String {
            switch self {
            case .header(let section): "header-\(section.rawValue)"
            case .beat(let beat): beat.id
            }
        }

        var isHeader: Bool {
            if case .header = self { true } else { false }
        }
    }

    /// A section's paragraphs, trimmed, blank lines skipped.
    static func paragraphs(in text: String) -> [String] {
        text.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    static func beats(in script: Script) -> [OutlineBeat] {
        var seen: [String: Int] = [:]
        return ScriptSection.allCases.flatMap { section in
            paragraphs(in: script[keyPath: section.text]).map { paragraph in
                let occurrence = seen[paragraph, default: 0]
                seen[paragraph] = occurrence + 1
                return OutlineBeat(id: "\(occurrence)|\(paragraph)", section: section, text: paragraph)
            }
        }
    }

    /// Every section header, each followed by its beats.
    static func rows(for script: Script) -> [Row] {
        let beats = beats(in: script)
        return ScriptSection.allCases.flatMap { section in
            [Row.header(section)] + beats.filter { $0.section == section }.map(Row.beat)
        }
    }

    /// The rows after a drag, with the same meaning as List's `onMove`.
    static func moving(_ rows: [Row], from source: IndexSet, to destination: Int) -> [Row] {
        let moved = source.sorted().map { rows[$0] }
        var result = rows.enumerated().filter { !source.contains($0.offset) }.map(\.element)
        let removedBefore = source.filter { $0 < destination }.count
        result.insert(contentsOf: moved, at: min(destination - removedBefore, result.count))
        return result
    }

    /// The script with its sections rebuilt from the rows. A beat belongs to
    /// the header above it (or the hook if it's above every header).
    /// Sections whose beats didn't change keep their exact text.
    static func applying(_ rows: [Row], to script: Script) -> Script {
        var current = ScriptSection.hook
        var grouped: [ScriptSection: [String]] = [:]
        for row in rows {
            switch row {
            case .header(let section): current = section
            case .beat(let beat): grouped[current, default: []].append(beat.text)
            }
        }
        var updated = script
        for section in ScriptSection.allCases {
            let original = script[keyPath: section.text]
            let beats = grouped[section] ?? []
            guard beats != paragraphs(in: original) else { continue }
            updated[keyPath: section.text] = beats.joined(separator: separator(for: original))
        }
        return updated
    }

    /// Keeps the section's own paragraph spacing: a blank line between
    /// paragraphs if it used one (or was empty), otherwise a single newline.
    static func separator(for text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty || trimmed.contains("\n\n") || paragraphs(in: trimmed).count < 2 { return "\n\n" }
        return "\n"
    }
}
