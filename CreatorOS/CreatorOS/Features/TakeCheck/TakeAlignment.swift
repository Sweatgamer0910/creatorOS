//
//  TakeAlignment.swift
//  CreatorOS
//
//  Take Check's arithmetic, in plain code (never the language model): line
//  the words of a take's transcript up against the script's words with a
//  word-level sequence alignment (edit distance with a traceback), then
//  read off what was skipped, what was added, how fast each section went
//  and where the long pauses are. Every number here comes from the
//  transcript's timings and the script's text.
//

import Foundation

/// One spoken word with where it sits in the take, in seconds.
nonisolated struct TimedWord: Codable, Hashable, Sendable {
    let text: String
    let start: TimeInterval
    let end: TimeInterval
}

/// A section of the script as it was when the take was checked.
nonisolated struct ScriptPassage: Hashable, Sendable {
    let section: ScriptSection
    let text: String
}

/// What Take Check found in one take.
nonisolated struct TakeReport: Hashable, Sendable {

    /// A script line that wasn't (mostly) said.
    struct SkippedLine: Hashable, Sendable, Identifiable {
        let id: Int
        let section: ScriptSection
        let text: String
        /// Where in the take it would have been said, if known.
        let at: TimeInterval?
    }

    /// Words said that aren't in the script: an ad-lib.
    struct AddedLine: Hashable, Sendable, Identifiable {
        let id: Int
        let section: ScriptSection
        let text: String
        let start: TimeInterval
        let wordCount: Int
    }

    /// A silence between two words.
    struct Pause: Hashable, Sendable, Identifiable {
        let id: Int
        let section: ScriptSection
        let start: TimeInterval
        let duration: TimeInterval
    }

    struct SectionResult: Hashable, Sendable, Identifiable {
        var id: ScriptSection { section }
        let section: ScriptSection
        /// False when the take doesn't read this section at all (a take of
        /// just the hook, say). Nothing in it counts as skipped then.
        let isInTake: Bool
        let lineCount: Int
        let scriptWordCount: Int
        let matchedWordCount: Int
        let spokenWordCount: Int
        /// When the section starts in the take, for seeking.
        let start: TimeInterval?
        let wordsPerMinute: Int?
        let skipped: [SkippedLine]
        let added: [AddedLine]
        let pauses: [Pause]
    }

    let sections: [SectionResult]
    let spokenWordCount: Int
    let matchedWordCount: Int
    let wordsPerMinute: Int?

    var sectionsInTake: [SectionResult] { sections.filter(\.isInTake) }
    var skippedCount: Int { sectionsInTake.reduce(0) { $0 + $1.skipped.count } }
    var addedCount: Int { sections.reduce(0) { $0 + $1.added.count } }
    var pauseCount: Int { sections.reduce(0) { $0 + $1.pauses.count } }
    /// The take has words, but almost none of them are the script's.
    var followsScript: Bool { !sectionsInTake.isEmpty }
}

nonisolated enum TakeAlignment {

    /// A gap between words this long or longer counts as a long pause.
    static let longPause: TimeInterval = 2
    /// Fewer unscripted words in a row than this are just rewording.
    static let minimumAddedWords = 3
    /// A line counts as skipped when less than this share of its words
    /// were said.
    static let skippedLineShare = 0.5
    /// A section counts as read in this take when at least this share of
    /// its words were said, or one of its lines of at least
    /// `readLineMinimumWords` was read, or it sits between two sections
    /// that were read (skipping a whole middle section is a skip, not a
    /// shorter take).
    static let sectionInTakeShare = 0.25
    static let readLineMinimumWords = 4
    /// Words per minute needs at least this much speech to mean anything.
    static let minimumPaceWords = 10
    static let minimumPaceSeconds: TimeInterval = 5
    /// About a 20-minute take against a 20-minute script. Longer pairs
    /// aren't checked rather than run out of memory.
    static let maximumCells = 16_000_000

    // MARK: Script lines

    struct Line: Hashable, Sendable {
        let section: ScriptSection
        let text: String
    }

    /// The script's lines: each paragraph split into sentences.
    static func lines(in passages: [ScriptPassage]) -> [Line] {
        passages.flatMap { passage in
            passage.text
                .split(whereSeparator: \.isNewline)
                .flatMap { paragraph -> [String] in
                    var sentences: [String] = []
                    let paragraph = String(paragraph)
                    paragraph.enumerateSubstrings(in: paragraph.startIndex..., options: .bySentences) { sentence, _, _, _ in
                        if let sentence { sentences.append(sentence) }
                    }
                    return sentences.isEmpty ? [paragraph] : sentences
                }
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !words(in: $0).isEmpty }
                .map { Line(section: passage.section, text: $0) }
        }
    }

    // MARK: Words

    /// Lowercased, accent-free words with punctuation removed. Digits stay
    /// digits and number words become digits, so "thirty" and "30" match.
    static func words(in text: String) -> [String] {
        let folded = text
            .folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
            .lowercased()
            .replacing(/(\d),(?=\d)/) { "\($0.1)" }
            .replacing("’", with: "'")
        return folded
            .split { !($0.isLetter || $0.isNumber || $0 == "'") }
            .map { String($0).replacing("'", with: "") }
            .filter { !$0.isEmpty }
            .map { numberWords[$0] ?? $0 }
    }

    private static let numberWords: [String: String] = [
        "zero": "0", "one": "1", "two": "2", "three": "3", "four": "4", "five": "5",
        "six": "6", "seven": "7", "eight": "8", "nine": "9", "ten": "10",
        "eleven": "11", "twelve": "12", "thirteen": "13", "fourteen": "14", "fifteen": "15",
        "sixteen": "16", "seventeen": "17", "eighteen": "18", "nineteen": "19", "twenty": "20",
        "thirty": "30", "forty": "40", "fifty": "50", "sixty": "60", "seventy": "70",
        "eighty": "80", "ninety": "90", "hundred": "100",
    ]

    /// Same word, allowing a plural "s" on longer words ("video", "videos").
    static func same(_ a: String, _ b: String) -> Bool {
        if a == b { return true }
        guard a.count >= 4, b.count >= 4 else { return false }
        return a.trimmingSuffix("s") == b.trimmingSuffix("s")
    }

    // MARK: Alignment

    enum Step: Hashable, Sendable {
        /// Script word `script` was said as transcript word `spoken`.
        case match(script: Int, spoken: Int)
        /// Said something else in its place.
        case substitute(script: Int, spoken: Int)
        /// Script word not said.
        case skip(script: Int)
        /// Spoken word not in the script.
        case add(spoken: Int)
    }

    // Costs: a substitution costs less than a skip plus an add, so a
    // misheard word lines up with the word it should have been.
    private static let skipCost: Int32 = 2
    private static let addCost: Int32 = 2
    private static let substituteCost: Int32 = 3

    /// The cheapest way to turn the script's words into the spoken words,
    /// as steps in order. Nil when the pair is too long to check.
    static func align(script: [String], spoken: [String]) -> [Step]? {
        let n = script.count, m = spoken.count
        guard (n + 1) * (m + 1) <= maximumCells else { return nil }

        // Two rows of costs, plus one byte per cell to trace back:
        // 0 diagonal, 1 skip (up), 2 add (left).
        var previous = (0...m).map { Int32($0) * addCost }
        var current = [Int32](repeating: 0, count: m + 1)
        var trace = [UInt8](repeating: 2, count: (n + 1) * (m + 1))
        for i in 0...n { trace[i * (m + 1)] = 1 }

        for i in 1...max(n, 1) where n > 0 {
            current[0] = Int32(i) * skipCost
            let word = script[i - 1]
            for j in 1...max(m, 1) where m > 0 {
                let diagonal = previous[j - 1] + (same(word, spoken[j - 1]) ? 0 : substituteCost)
                let up = previous[j] + skipCost
                let left = current[j - 1] + addCost
                var best = diagonal, move: UInt8 = 0
                if up < best { best = up; move = 1 }
                if left < best { best = left; move = 2 }
                current[j] = best
                trace[i * (m + 1) + j] = move
            }
            swap(&previous, &current)
        }

        var steps: [Step] = []
        steps.reserveCapacity(n + m)
        var i = n, j = m
        while i > 0 || j > 0 {
            let move = (i > 0 && j > 0) ? trace[i * (m + 1) + j] : (i > 0 ? 1 : 2)
            switch move {
            case 0:
                steps.append(same(script[i - 1], spoken[j - 1])
                    ? .match(script: i - 1, spoken: j - 1)
                    : .substitute(script: i - 1, spoken: j - 1))
                i -= 1; j -= 1
            case 1:
                steps.append(.skip(script: i - 1)); i -= 1
            default:
                steps.append(.add(spoken: j - 1)); j -= 1
            }
        }
        return steps.reversed()
    }

    // MARK: Report

    /// Compares a take's transcript with the script. Nil when the take and
    /// script are too long to compare on this iPhone.
    static func report(passages: [ScriptPassage], words timed: [TimedWord]) -> TakeReport? {
        let lines = lines(in: passages)

        // Script words, each knowing its line.
        var scriptWords: [String] = []
        var lineOfWord: [Int] = []
        for (index, line) in lines.enumerated() {
            let lineWords = words(in: line.text)
            scriptWords += lineWords
            lineOfWord += Array(repeating: index, count: lineWords.count)
        }

        // Spoken words. A transcript "word" can hold two ("30-day"), so
        // keep which timed word each came from.
        var spokenWords: [String] = []
        var timedOfSpoken: [Int] = []
        for (index, word) in timed.enumerated() {
            let parts = words(in: word.text)
            spokenWords += parts
            timedOfSpoken += Array(repeating: index, count: parts.count)
        }

        guard let steps = align(script: scriptWords, spoken: spokenWords) else { return nil }

        // Walk the steps once: what each script word became, where each
        // spoken word belongs, and where in time each skipped word was due.
        var matchedScript = [Bool](repeating: false, count: scriptWords.count)
        var dueAt = [TimeInterval?](repeating: nil, count: scriptWords.count)
        var scriptOfSpoken = [Int?](repeating: nil, count: spokenWords.count)
        var isMatchedSpoken = [Bool](repeating: false, count: spokenWords.count)
        var lastTime: TimeInterval?
        for step in steps {
            switch step {
            case .match(let s, let t):
                matchedScript[s] = true
                isMatchedSpoken[t] = true
                scriptOfSpoken[t] = s
                lastTime = timed[timedOfSpoken[t]].end
            case .substitute(let s, let t):
                scriptOfSpoken[t] = s
                dueAt[s] = timed[timedOfSpoken[t]].start
                lastTime = timed[timedOfSpoken[t]].end
            case .skip(let s):
                dueAt[s] = lastTime ?? timed.first?.start
            case .add(let t):
                lastTime = timed[timedOfSpoken[t]].end
            }
        }

        // Which section each spoken word belongs to: the one of the script
        // word it lines up with, else the nearest one before (or after).
        var sectionOfSpoken = [ScriptSection?](repeating: nil, count: spokenWords.count)
        var carried: ScriptSection?
        for t in spokenWords.indices {
            if let s = scriptOfSpoken[t] { carried = lines[lineOfWord[s]].section }
            sectionOfSpoken[t] = carried
        }
        carried = nil
        for t in spokenWords.indices.reversed() {
            if let section = sectionOfSpoken[t] { carried = section } else { sectionOfSpoken[t] = carried }
        }

        // Section of each timed word (by its first part), for pauses.
        var sectionOfTimed = [ScriptSection?](repeating: nil, count: timed.count)
        for t in spokenWords.indices.reversed() { sectionOfTimed[timedOfSpoken[t]] = sectionOfSpoken[t] }

        // Ad-libs: runs of spoken words that don't match the script.
        var added: [TakeReport.AddedLine] = []
        var runStart: Int?
        for t in 0...spokenWords.count {
            let unmatched = t < spokenWords.count && !isMatchedSpoken[t]
            if unmatched, runStart == nil { runStart = t }
            if !unmatched, let start = runStart {
                if t - start >= minimumAddedWords, let section = sectionOfSpoken[start] {
                    let first = timedOfSpoken[start], last = timedOfSpoken[t - 1]
                    added.append(.init(
                        id: start, section: section,
                        text: timed[first...last].map(\.text).joined(separator: " "),
                        start: timed[first].start, wordCount: t - start
                    ))
                }
                runStart = nil
            }
        }

        // Long pauses between consecutive words.
        var pauses: [TakeReport.Pause] = []
        for index in timed.indices.dropFirst() {
            let gap = timed[index].start - timed[index - 1].end
            if gap >= longPause, let section = sectionOfTimed[index - 1] ?? sectionOfTimed[index] {
                pauses.append(.init(id: index, section: section, start: timed[index - 1].end, duration: gap))
            }
        }

        // Per line: how much of it was said.
        var lineWords = [Int](repeating: 0, count: lines.count)
        var lineMatched = [Int](repeating: 0, count: lines.count)
        var lineDue = [TimeInterval?](repeating: nil, count: lines.count)
        for s in scriptWords.indices {
            let line = lineOfWord[s]
            lineWords[line] += 1
            if matchedScript[s] { lineMatched[line] += 1 }
            if lineDue[line] == nil { lineDue[line] = dueAt[s] }
        }

        func isRead(_ line: Int) -> Bool {
            Double(lineMatched[line]) >= Double(lineWords[line]) * skippedLineShare
        }
        var inTake = passages.map { passage -> Bool in
            let lineIndices = lines.indices.filter { lines[$0].section == passage.section }
            let scriptCount = lineIndices.reduce(0) { $0 + lineWords[$1] }
            let matched = lineIndices.reduce(0) { $0 + lineMatched[$1] }
            guard scriptCount > 0 else { return false }
            return Double(matched) >= Double(scriptCount) * sectionInTakeShare
                || lineIndices.contains { lineWords[$0] >= readLineMinimumWords && isRead($0) }
        }
        if let first = inTake.firstIndex(of: true), let last = inTake.lastIndex(of: true) {
            for index in first...last { inTake[index] = true }
        }

        let sections = passages.enumerated().map { position, passage -> TakeReport.SectionResult in
            let section = passage.section
            let lineIndices = lines.indices.filter { lines[$0].section == section }
            let scriptCount = lineIndices.reduce(0) { $0 + lineWords[$1] }
            let matched = lineIndices.reduce(0) { $0 + lineMatched[$1] }
            let isInTake = inTake[position]

            let skipped: [TakeReport.SkippedLine] = isInTake
                ? lineIndices.compactMap { index in
                    !isRead(index)
                        ? .init(id: index, section: section, text: lines[index].text, at: lineDue[index])
                        : nil
                }
                : []

            // Pace: every word said in this section, over the time from
            // its first word to its last.
            let spokenHere = spokenWords.indices.filter { sectionOfSpoken[$0] == section }
            var start: TimeInterval?, pace: Int?
            if isInTake, let first = spokenHere.first, let last = spokenHere.last {
                start = timed[timedOfSpoken[first]].start
                let seconds = timed[timedOfSpoken[last]].end - timed[timedOfSpoken[first]].start
                if spokenHere.count >= minimumPaceWords, seconds >= minimumPaceSeconds {
                    pace = Int((Double(spokenHere.count) / (seconds / 60)).rounded())
                }
            }

            return .init(
                section: section, isInTake: isInTake,
                lineCount: lineIndices.count, scriptWordCount: scriptCount,
                matchedWordCount: matched, spokenWordCount: isInTake ? spokenHere.count : 0,
                start: start, wordsPerMinute: pace, skipped: skipped,
                added: isInTake ? added.filter { $0.section == section } : [],
                pauses: isInTake ? pauses.filter { $0.section == section } : []
            )
        }

        var overallPace: Int?
        if let first = timed.first, let last = timed.last, spokenWords.count >= minimumPaceWords {
            let seconds = last.end - first.start
            if seconds >= minimumPaceSeconds {
                overallPace = Int((Double(spokenWords.count) / (seconds / 60)).rounded())
            }
        }

        return TakeReport(
            sections: sections,
            spokenWordCount: spokenWords.count,
            matchedWordCount: matchedScript.filter { $0 }.count,
            wordsPerMinute: overallPace
        )
    }
}

private extension String {
    nonisolated func trimmingSuffix(_ suffix: String) -> Substring {
        hasSuffix(suffix) ? dropLast(suffix.count) : self[...]
    }
}
