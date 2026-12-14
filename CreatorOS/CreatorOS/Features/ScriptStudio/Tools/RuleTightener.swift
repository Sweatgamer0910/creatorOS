//
//  RuleTightener.swift
//  CreatorOS
//
//  "Tighten this" without AI: cuts filler words and swaps wordy phrases for
//  short ones, in code. It never rewords anything else, so the meaning and
//  voice stay the creator's. The result is a proposal; the text changes
//  only on Accept. The Writer's tighten (WriterTask.tighten) goes further
//  when Apple Intelligence is available.
//

import Foundation

nonisolated enum RuleTightener {

    struct Result: Hashable, Sendable {
        let text: String
        /// What changed, in plain words ("Cut “really” ×2").
        let changes: [String]

        var didChange: Bool { !changes.isEmpty }
    }

    /// Words that rarely change the meaning of a spoken line.
    static let fillerWords: Set<String> = [
        "really", "just", "very", "actually", "basically", "literally",
        "honestly", "totally", "simply", "definitely",
    ]

    /// Wordy phrases and their short forms. Safe in any sentence.
    static let shorterPhrases: [(long: String, short: String)] = [
        ("due to the fact that", "because"),
        ("at this point in time", "now"),
        ("in the event that", "if"),
        ("for the purpose of", "for"),
        ("in order to", "to"),
        ("is able to", "can"),
        ("are able to", "can"),
        ("was able to", "could"),
        ("a majority of", "most"),
    ]

    static func tighten(_ text: String) -> Result {
        var changes: [String] = []
        var lines = text.components(separatedBy: "\n")

        for (long, short) in shorterPhrases {
            var count = 0
            for index in lines.indices {
                let (updated, replaced) = replacing(long, with: short, in: lines[index])
                lines[index] = updated
                count += replaced
            }
            if count > 0 { changes.append("\u{201C}\(long)\u{201D} \u{2192} \u{201C}\(short)\u{201D}\(times(count))") }
        }

        var cuts: [String: Int] = [:]
        lines = lines.map { cuttingFiller(from: $0, counts: &cuts) }
        for word in cuts.keys.sorted() {
            changes.append("Cut \u{201C}\(word)\u{201D}\(times(cuts[word] ?? 0))")
        }
        return Result(text: lines.joined(separator: "\n"), changes: changes)
    }

    private static func times(_ count: Int) -> String {
        count > 1 ? " \u{00D7}\(count)" : ""
    }

    /// Whole-word, case-insensitive. Keeps a capital at the start.
    private static func replacing(_ long: String, with short: String, in line: String) -> (String, Int) {
        var result = line
        var count = 0
        var searchStart = result.startIndex
        while let range = result.range(of: long, options: .caseInsensitive, range: searchStart..<result.endIndex) {
            let before = range.lowerBound == result.startIndex ? nil : result[result.index(before: range.lowerBound)]
            let after = range.upperBound == result.endIndex ? nil : result[range.upperBound]
            guard before.map({ !$0.isLetter }) ?? true, after.map({ !$0.isLetter }) ?? true else {
                searchStart = range.upperBound
                continue
            }
            let isCapital = result[range].first?.isUppercase == true
            let replacement = isCapital ? short.prefix(1).uppercased() + short.dropFirst() : short
            result.replaceSubrange(range, with: replacement)
            searchStart = result.index(range.lowerBound, offsetBy: replacement.count)
            count += 1
        }
        return (result, count)
    }

    /// Drops filler words that stand alone. A filler with punctuation
    /// attached ("really,") is left, since cutting it could break the line.
    private static func cuttingFiller(from line: String, counts: inout [String: Int]) -> String {
        let tokens = line.split(separator: " ", omittingEmptySubsequences: false).map(String.init)
        var kept: [String] = []
        // A line that is only a filler word stays as it is.
        let canCut = tokens.filter { !$0.isEmpty }.count > 1
        var capitalizeNext = false
        for token in tokens {
            let lower = token.lowercased()
            let startsSentence = kept.last(where: { !$0.isEmpty }).map { $0.last.map { ".!?".contains($0) } ?? false } ?? true
            if canCut, fillerWords.contains(lower) {
                counts[lower, default: 0] += 1
                if startsSentence, token.first?.isUppercase == true { capitalizeNext = true }
                continue
            }
            if capitalizeNext, !token.isEmpty {
                kept.append(token.prefix(1).uppercased() + token.dropFirst())
                capitalizeNext = false
            } else {
                kept.append(token)
            }
        }
        return kept.joined(separator: " ")
    }
}
