//
//  ScriptSection.swift
//  CreatorOS
//
//  The four parts of every script, in reading order, plus word counts and
//  the read-time estimate shared by Script Studio and the Teleprompter.
//

import Foundation

enum ScriptSection: String, CaseIterable, Identifiable {
    case hook, intro, body, outro

    var id: Self { self }

    var title: String {
        switch self {
        case .hook: "Hook"
        case .intro: "Intro"
        case .body: "Body"
        case .outro: "Outro"
        }
    }

    /// Placeholder that teaches what the section is for.
    var prompt: String {
        switch self {
        case .hook: "The first few seconds. Why should they keep watching?"
        case .intro: "Set up the promise of the video."
        case .body: "The main content, point by point."
        case .outro: "Wrap up and tell them what to do next."
        }
    }

    var text: WritableKeyPath<Script, String> {
        switch self {
        case .hook: \.hook
        case .intro: \.intro
        case .body: \.body
        case .outro: \.outro
        }
    }

    var isComplete: WritableKeyPath<Script, Bool> {
        switch self {
        case .hook: \.hookComplete
        case .intro: \.introComplete
        case .body: \.bodyComplete
        case .outro: \.outroComplete
        }
    }
}

extension Script {
    static func wordCount(of text: String) -> Int {
        text.split(whereSeparator: \.isWhitespace).count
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
