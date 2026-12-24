//
//  ScriptSection.swift
//  CreatorOS
//
//  Word counts and the read-time estimate shared by Script Studio and the
//  Teleprompter. The ScriptSection enum itself lives in Models.swift, since
//  team contributions can target a section.
//

import Foundation

nonisolated extension Script {
    /// Runs of non-whitespace. Counted over Unicode scalars without making
    /// substrings, because the editor counts every section on every
    /// keystroke and a long script has thousands of words.
    static func wordCount(of text: String) -> Int {
        var count = 0
        var inWord = false
        for scalar in text.unicodeScalars {
            if scalar.properties.isWhitespace {
                inWord = false
            } else if !inWord {
                inWord = true
                count += 1
            }
        }
        return count
    }

    func wordCount(of section: ScriptSection) -> Int {
        Self.wordCount(of: self[keyPath: section.text])
    }

    var totalWordCount: Int {
        ScriptSection.allCases.reduce(0) { $0 + wordCount(of: $1) }
    }

    var completedSectionCount: Int {
        ScriptSection.allCases.filter { self[keyPath: $0.isComplete] }.count
    }

    /// Sections that have something to read, in order.
    var readableSections: [(section: ScriptSection, text: String)] {
        ScriptSection.allCases.compactMap { section in
            let text = self[keyPath: section.text].trimmingCharacters(in: .whitespacesAndNewlines)
            return text.isEmpty ? nil : (section, text)
        }
    }

    /// "About 3 min read", always phrased as an estimate (see CLAUDE.md).
    var readTimeLabel: String {
        guard totalWordCount > 0 else { return "Nothing to read yet" }
        let minutes = estimatedReadMinutes
        if minutes < 1 { return "Under a minute to read" }
        return "About \(Int(minutes.rounded())) min read"
    }

    /// Spoken by VoiceOver in place of `readTimeLabel`.
    var readTimeAccessibilityLabel: String {
        guard totalWordCount > 0 else { return "Nothing to read yet" }
        let minutes = estimatedReadMinutes
        if minutes < 1 { return "Under a minute to read, estimated" }
        let rounded = Int(minutes.rounded())
        return "About \(rounded) minute\(rounded == 1 ? "" : "s") to read, estimated"
    }
}
