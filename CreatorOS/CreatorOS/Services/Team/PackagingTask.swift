//
//  PackagingTask.swift
//  CreatorOS
//
//  What the Packager does, its small prompt, and the rules its output goes
//  through in code: titles in the creator's style with a reason and a label
//  each, and a text-only thumbnail brief. No image generation, and no claims
//  about click-through rate: the model is told not to make them, and code
//  removes any that slip through (PackagingHonesty).
//
//  No FoundationModels dependency: the mock engine uses this too.
//

import Foundation

nonisolated enum PackagingTask: Hashable, Sendable {
    /// Five title options. Each becomes its own proposal.
    case titles
    /// Subject, emotion, at most four words of text, and colors.
    case thumbnailBrief

    var target: ContributionTarget {
        switch self {
        case .titles: .titleOptions
        case .thumbnailBrief: .thumbnail
        }
    }

    /// For the presence pill: "Packager is writing the titles…".
    var activity: String {
        switch self {
        case .titles: "writing"
        case .thumbnailBrief: "sketching in words"
        }
    }

    static let titleCount = 5
    static let maxThumbnailWords = 4
}

/// Everything the Packager may read, gathered by code.
nonisolated struct PackagingContext: Hashable, Sendable {
    var roomTitle: String
    var brief: String
    var memory: [ChannelMemoryEntry]
    /// The creator's published titles: their style, from listPastTitles.
    var pastTitles: [String]
    /// Titles already kept for this video, so new ones aren't repeats.
    var keptTitles: [String]
}

nonisolated struct PackagingRequest: Hashable, Sendable {
    var roomID: VideoRoom.ID
    var task: PackagingTask
    var context: PackagingContext
}

// MARK: - Text the creator sees

/// How packaging proposals are written down, and read back on Accept.
nonisolated enum PackagingText {

    /// A title proposal: the title on the first line, the reason after.
    static func titleBody(title: String, reason: String) -> String {
        reason.isEmpty ? title : "\(title)\nWhy: \(reason)"
    }

    /// The title alone, for adding to the room's title options.
    static func title(from body: String) -> String {
        let first = body.split(separator: "\n", maxSplits: 1).first.map(String.init) ?? body
        return first.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: "\"“”")))
    }

    /// At most `maxThumbnailWords` words, enforced here rather than trusted.
    static func thumbnailWords(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace)
            .prefix(PackagingTask.maxThumbnailWords)
            .joined(separator: " ")
            .trimmingCharacters(in: CharacterSet(charactersIn: "\"“”"))
    }

    /// `countsWords` adds the word count, which code computes. Honesty
    /// checks use the version without it, so a count code wrote is never
    /// mistaken for a number the model made up.
    static func thumbnailBody(subject: String, emotion: String, words: String, colors: [String], countsWords: Bool = true) -> String {
        let count = words.split(whereSeparator: \.isWhitespace).count
        let countNote = countsWords ? " (\(count) \(count == 1 ? "word" : "words"))" : ""
        var lines = [
            "Subject: \(subject)",
            "Emotion: \(emotion)",
            words.isEmpty ? "Text: none" : "Text: \"\(words)\"\(countNote)",
        ]
        if !colors.isEmpty { lines.append("Colors: \(colors.joined(separator: ", "))") }
        return lines.joined(separator: "\n")
    }
}

// MARK: - Honesty

nonisolated enum PackagingHonesty {

    /// Phrases that claim (or predict) click-through. The Packager never
    /// gets to make that claim: there's no data for it on this device.
    private static let clickClaim = /(?i)click[- ]?through|\bctr\b|click rate|more clicks|get clicks|earn clicks|clicks? more|clickable|outperform/

    /// The text with any sentence that makes a click claim removed.
    static func withoutClickClaims(_ text: String) -> (text: String, removedAny: Bool) {
        let sentences = text.split(omittingEmptySubsequences: true) { ".!?".contains($0) }
            .map { $0.trimmingCharacters(in: .whitespaces) }
        let kept = sentences.filter { $0.firstMatch(of: clickClaim) == nil }
        guard kept.count != sentences.count else { return (text.trimmingCharacters(in: .whitespacesAndNewlines), false) }
        let joined = kept.joined(separator: ". ")
        return (joined.isEmpty ? "" : joined + ".", true)
    }

    /// One title option's final wording and label. A reason that lost a
    /// click claim, or had none, can't carry more than Exploratory.
    static func titleOption(
        title: String,
        reason: String,
        kind: InsightKind,
        confidence: InsightConfidence,
        evidence: [String],
        sourceText: String
    ) -> (body: String, kind: InsightKind, confidence: InsightConfidence, evidence: [String])? {
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: "\"“”")))
        guard !cleanTitle.isEmpty else { return nil }
        let filtered = withoutClickClaims(reason.trimmingCharacters(in: .whitespacesAndNewlines))
        let body = PackagingText.titleBody(title: cleanTitle, reason: filtered.text)
        var label = TeamHonesty.label(
            kind: kind, confidence: confidence, evidence: evidence, body: body, sourceText: sourceText
        )
        if filtered.removedAny || filtered.text.isEmpty {
            label = (label.kind == .fact ? .hypothesis : label.kind, .exploratory, label.evidence)
        }
        return (body, label.kind, label.confidence, label.evidence)
    }
}

// MARK: - Prompt

nonisolated enum PackagingPrompt {

    static let levels = 0..<3

    private struct Limits {
        let pastTitles: Int
        let memoryEntries: Int
        let briefCharacters: Int
    }

    private static func limits(for level: Int) -> Limits {
        switch level {
        case 0: Limits(pastTitles: 15, memoryEntries: 5, briefCharacters: 700)
        case 1: Limits(pastTitles: 8, memoryEntries: 3, briefCharacters: 350)
        default: Limits(pastTitles: 4, memoryEntries: 2, briefCharacters: 160)
        }
    }

    static let instructions = """
        You are the Packager on a YouTube creator's team in CreatorOS. You are an AI teammate, not a person. \
        You make a video's promise clear in its title and thumbnail.

        Rules:
        - Write in the creator's style: match the length, tone and wording of their published titles and Channel Memory.
        - Never claim or predict click-through rate, clicks, views or performance. There is no data for that. \
        Give reasons about clarity, the promise, and fit with the creator's style.
        - Never use anything listed under Avoid in Channel Memory.
        - You describe thumbnails in words only. You don't make images.
        - Use only facts and numbers that appear in the prompt. Never invent a number.
        - In evidence, quote the exact prompt lines you relied on, one per item. If none, leave evidence empty.
        - kind: recommendation for a suggestion; pattern when it follows something across their published titles; \
        hypothesis for a guess. confidence: high only when the prompt directly supports it; exploratory when unsure.
        """

    static func build(_ request: PackagingRequest, level: Int) -> TeamPrompt {
        let limits = limits(for: level)
        let context = request.context
        var lines = ["Video: \(context.roomTitle)"]
        let brief = context.brief.trimmingCharacters(in: .whitespacesAndNewlines)
        lines.append("Brief: \(brief.isEmpty ? "(none yet)" : clip(brief, to: limits.briefCharacters))")

        let order: [MemoryCategory] = [.voice, .avoid, .audience, .lesson, .format]
        let memory = context.memory.sorted {
            (order.firstIndex(of: $0.category) ?? order.count) < (order.firstIndex(of: $1.category) ?? order.count)
        }
        lines.append(contentsOf: memory.prefix(limits.memoryEntries).map {
            "Channel Memory (\($0.category.label)): \(clip($0.text, to: 200))"
        })
        if context.pastTitles.isEmpty {
            lines.append("Published titles: none yet.")
        } else {
            lines.append(contentsOf: context.pastTitles.prefix(limits.pastTitles).map { "Published title: \($0)" })
        }
        if request.task == .titles {
            lines.append(contentsOf: context.keptTitles.map { "Already kept: \($0)" })
        }
        let contextText = lines.joined(separator: "\n")
        return TeamPrompt(context: contextText, prompt: "\(contextText)\n\nJob: \(instruction(for: request.task))")
    }

    private static func instruction(for task: PackagingTask) -> String {
        switch task {
        case .titles:
            "Write five different title options for this video in the creator's style, none repeating an " +
            "already kept title. For each, give a one-line reason about clarity or fit, and its own kind and confidence."
        case .thumbnailBrief:
            "Describe a thumbnail in words only: the subject, the emotion on screen, " +
            "at most four words of text (or none), and two or three colors."
        }
    }

    private static func clip(_ text: String, to limit: Int) -> String {
        text.count <= limit ? text : String(text.prefix(limit)) + "…"
    }
}
