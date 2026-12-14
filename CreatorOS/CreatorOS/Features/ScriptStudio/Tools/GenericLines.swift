//
//  GenericLines.swift
//  CreatorOS
//
//  "Flag generic lines", rules first. Three plain checks run in code on
//  every sentence: stock phrases, filler openers and repeated words. Each
//  flag says exactly what was found, so it's a Fact. The Writer can then
//  suggest a rewrite for one flagged line, as a proposal.
//

import Foundation

nonisolated struct LineFlag: Identifiable, Hashable, Sendable {
    enum Rule: String, Hashable, Sendable {
        case stockPhrase, fillerOpener, repeatedWord
    }

    let section: ScriptSection
    /// The sentence, as written.
    let line: String
    let rule: Rule
    /// The phrase or word the rule found, lowercased.
    let match: String

    var id: String { "\(section.rawValue)|\(rule.rawValue)|\(match)|\(line)" }

    /// What was found, in plain words.
    var detail: String {
        switch rule {
        case .stockPhrase: "Stock phrase: \u{201C}\(match)\u{201D}"
        case .fillerOpener: "Opens with \u{201C}\(match.capitalizedFirst)\u{201D}"
        case .repeatedWord: "\u{201C}\(match)\u{201D} is repeated close together"
        }
    }

    /// What the Writer is asked to fix, for `WriterTask.fixLine`.
    var issue: String {
        switch rule {
        case .stockPhrase: "it uses the stock phrase \"\(match)\""
        case .fillerOpener: "it opens with the filler \"\(match)\""
        case .repeatedWord: "it repeats the word \"\(match)\""
        }
    }
}

nonisolated enum GenericLines {

    /// Phrases heard in a thousand videos. Matched as whole words.
    static let stockPhrases = [
        "at the end of the day", "without further ado", "in today's video", "in this video",
        "let's dive in", "let's dive into", "let's get into it", "let's jump into", "let's jump right in",
        "game changer", "game-changer", "it is what it is", "think outside the box",
        "in this day and age", "needless to say", "you won't believe", "smash that like button",
        "make sure to like and subscribe", "don't forget to subscribe", "hey guys", "what's up guys",
        "welcome back to my channel", "welcome back to the channel", "take it to the next level",
        "level up", "at this point in time", "when it comes to", "the truth is", "believe it or not",
        "last but not least", "all in all", "it goes without saying", "the rest is history",
    ]

    /// Sentence openers that delay the point.
    static let fillerOpeners = [
        "okay so", "ok so", "alright so", "so", "basically", "um", "uh", "well", "alright",
        "honestly", "literally", "you know", "i mean", "anyway", "anyways", "like",
    ]

    /// Words too common to call repeated.
    static let commonWords: Set<String> = [
        "that", "this", "with", "have", "from", "they", "them", "what", "your", "about", "there",
        "their", "were", "been", "will", "would", "could", "should", "when", "then", "than", "into",
        "just", "like", "some", "more", "only", "also", "very", "really", "it's", "don't", "i'm",
        "that's", "you're", "here", "which", "where", "because", "these", "those", "being", "does",
        "even", "every", "much", "many", "most", "other", "over", "same", "each", "make", "made",
    ]

    /// Every flag in the script, in reading order.
    static func flags(in script: Script) -> [LineFlag] {
        ScriptSection.allCases.flatMap { flags(in: script[keyPath: $0.text], section: $0) }
    }

    static func flags(in text: String, section: ScriptSection) -> [LineFlag] {
        var flags: [LineFlag] = []
        var previousWords: [String] = []
        for line in sentences(in: text) {
            let normalized = normalize(line)
            let padded = " \(normalized) "
            // A phrase inside a longer one ("let's dive into") is one flag.
            var phrases: [String] = []
            for phrase in stockPhrases where padded.contains(" \(normalize(phrase)) ") {
                let key = normalize(phrase)
                if !phrases.contains(where: { $0.contains(key) || key.contains($0) }) { phrases.append(key) }
                else if let index = phrases.firstIndex(where: { key.contains($0) }) { phrases[index] = key }
            }
            for phrase in phrases {
                flags.append(LineFlag(section: section, line: line, rule: .stockPhrase, match: phrase))
            }
            if let opener = fillerOpeners.first(where: { normalized == $0 || normalized.hasPrefix($0 + " ") }) {
                flags.append(LineFlag(section: section, line: line, rule: .fillerOpener, match: opener))
            }
            let words = normalized.split(separator: " ").map(String.init)
            for word in repeatedWords(in: words, previous: previousWords) {
                flags.append(LineFlag(section: section, line: line, rule: .repeatedWord, match: word))
            }
            previousWords = words
        }
        return flags
    }

    /// A word said twice in a row ("the the"), or a content word used
    /// twice in this sentence or again right after the sentence before.
    static func repeatedWords(in words: [String], previous: [String]) -> [String] {
        var found: [String] = []
        for (index, word) in words.enumerated() where index > 0 && word == words[index - 1] {
            if !found.contains(word) { found.append(word) }
        }
        let content = words.filter { $0.count >= 4 && !commonWords.contains($0) }
        let earlier = Set(previous.filter { $0.count >= 4 && !commonWords.contains($0) })
        var counts: [String: Int] = [:]
        for word in content {
            counts[word, default: 0] += 1
            let isRepeat = counts[word, default: 0] == 2 || (counts[word] == 1 && earlier.contains(word))
            if isRepeat, !found.contains(word) { found.append(word) }
        }
        return found
    }

    /// Paragraphs split into sentences, trimmed.
    static func sentences(in text: String) -> [String] {
        ScriptBeats.paragraphs(in: text).flatMap { paragraph -> [String] in
            var sentences: [String] = []
            paragraph.enumerateSubstrings(in: paragraph.startIndex..., options: .bySentences) { sentence, _, _, _ in
                if let sentence { sentences.append(sentence.trimmingCharacters(in: .whitespacesAndNewlines)) }
            }
            return sentences.isEmpty ? [paragraph] : sentences.filter { !$0.isEmpty }
        }
    }

    /// Lowercased words separated by single spaces; apostrophes kept
    /// (straightened) and hyphens kept, other punctuation dropped.
    static func normalize(_ text: String) -> String {
        text.lowercased()
            .replacing("\u{2019}", with: "'")
            .split { !($0.isLetter || $0.isNumber || $0 == "'" || $0 == "-") }
            .joined(separator: " ")
    }
}

private nonisolated extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
