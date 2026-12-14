//
//  StyleProfile.swift
//  CreatorOS
//
//  "Match my style", rules first. Code counts how the creator writes in
//  their past scripts (sentence length, contractions, talking to "you",
//  questions) and compares a section against it. Those are counts, so
//  they're Facts. The Writer can then rewrite the section using two short
//  excerpts from past scripts as examples (StyleExamples), sized to fit
//  the on-device context window.
//

import Foundation

nonisolated struct StyleProfile: Hashable, Sendable {
    let words: Int
    let sentences: Int
    /// Words per sentence.
    let averageSentenceWords: Double
    /// Per 100 words.
    let contractionsPer100: Double
    /// "You", "your" and "you're" per 100 words.
    let youPer100: Double
    /// Share of sentences that are questions, 0 to 1.
    let questionShare: Double

    /// Too few words to say anything about a style.
    static let minimumWords = 40

    init?(text: String) {
        let sentences = GenericLines.sentences(in: text)
        let words = text.split(whereSeparator: \.isWhitespace)
        guard words.count >= Self.minimumWords, !sentences.isEmpty else { return nil }
        let normalized = words.map { GenericLines.normalize(String($0)) }
        self.words = words.count
        self.sentences = sentences.count
        averageSentenceWords = Double(words.count) / Double(sentences.count)
        contractionsPer100 = Double(normalized.filter { $0.contains("'") }.count) / Double(words.count) * 100
        youPer100 = Double(normalized.filter { ["you", "your", "you're", "yours", "you'll", "you've"].contains($0) }.count)
            / Double(words.count) * 100
        questionShare = Double(sentences.filter { $0.hasSuffix("?") }.count) / Double(sentences.count)
    }

    /// The creator's style across past scripts, all text together.
    init?(scripts: [Script]) {
        let text = scripts.map { script in
            ScriptSection.allCases.map { script[keyPath: $0.text] }.joined(separator: "\n")
        }.joined(separator: "\n")
        self.init(text: text)
    }

    /// Plain comparisons where this section differs noticeably from the
    /// creator's usual. Each is a count, stated as one.
    func differences(from usual: StyleProfile) -> [String] {
        var lines: [String] = []
        let length = averageSentenceWords / usual.averageSentenceWords
        if length > 1.3 || length < 0.7 {
            lines.append("Sentences here average \(Int(averageSentenceWords.rounded())) words; yours usually average \(Int(usual.averageSentenceWords.rounded())).")
        }
        if abs(contractionsPer100 - usual.contractionsPer100) >= 2 {
            lines.append("\(Self.per100(contractionsPer100)) contractions per 100 words here; \(Self.per100(usual.contractionsPer100)) in your past scripts.")
        }
        if abs(youPer100 - usual.youPer100) >= 2 {
            lines.append("\u{201C}You\u{201D} \(Self.per100(youPer100)) times per 100 words here; \(Self.per100(usual.youPer100)) in your past scripts.")
        }
        if abs(questionShare - usual.questionShare) >= 0.15 {
            lines.append("\(Int((questionShare * 100).rounded()))% of sentences here are questions; \(Int((usual.questionShare * 100).rounded()))% in your past scripts.")
        }
        return lines
    }

    private static func per100(_ value: Double) -> String {
        value < 10 ? String(format: "%.1f", value) : String(Int(value.rounded()))
    }
}

/// The two excerpts "match my style" sends the Writer as examples.
nonisolated enum StyleExamples {

    static let count = 2
    /// Characters per excerpt at each prompt level. About four characters
    /// a token, so level 0 spends roughly 300 tokens on both examples.
    static let characterLimits = [600, 350, 200]

    /// Past scripts with enough words to learn from, excluding the one
    /// being edited, most recently edited first. The first `count` are the
    /// examples.
    static func pastScripts(from scripts: [Script], excluding id: Script.ID) -> [Script] {
        scripts
            .filter { $0.id != id && Script.wordCount(of: bodyText(of: $0)) >= StyleProfile.minimumWords }
            .sorted { $0.updatedAt > $1.updatedAt }
    }

    /// The prose of a script, hook to outro.
    static func bodyText(of script: Script) -> String {
        ScriptSection.allCases
            .map { script[keyPath: $0.text].trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
    }

    /// One excerpt, cut at the last sentence that fits.
    static func excerpt(of script: Script, limit: Int) -> String {
        let text = bodyText(of: script)
        guard text.count > limit else { return text }
        var kept = ""
        for sentence in GenericLines.sentences(in: text) {
            let next = kept.isEmpty ? sentence : "\(kept) \(sentence)"
            if next.count > limit { break }
            kept = next
        }
        return kept.isEmpty ? String(text.prefix(limit)) : kept
    }
}
