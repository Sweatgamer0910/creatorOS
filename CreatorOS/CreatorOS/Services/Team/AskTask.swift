//
//  AskTask.swift
//  CreatorOS
//
//  "Ask about this": the Analyst rewords code's answer (AskFacts) in plain
//  words, and code checks it. The model never works a number out, never
//  picks the evidence or the next step, and may only offer a reason when
//  the creator asked why, labeled a Hypothesis. When its wording fails a
//  check, code's own sentence is shown instead.
//
//  No FoundationModels dependency: the mock engine uses this too.
//

import Foundation

nonisolated struct AskRequest: Hashable, Sendable {
    /// What the creator asked, in their words. Never part of the source
    /// the answer is checked against: a number in the question isn't data.
    var question: String
    var facts: AskFacts
}

/// The Analyst's wording, already checked by AskHonesty.
nonisolated struct AskWording: Hashable, Sendable {
    let kind: InsightKind
    let confidence: InsightConfidence
    let text: String
}

nonisolated enum AskEvent: Hashable, Sendable {
    /// The answer so far.
    case partial(String)
    /// The finished, checked wording. Arrives once.
    case completed(AskWording)
}

nonisolated enum AskPrompt {

    static let levels = 0..<1

    static let instructions = """
        You are the Analyst on a YouTube creator's team in CreatorOS. You are an AI teammate, not a person. \
        You reword a plain answer that code already worked out from YouTube's public counts.

        Rules:
        - One or two short, kind sentences that answer the question.
        - Keep every number and date exactly as written in the plain answer. Never calculate, round, \
        estimate or add a number.
        - Never predict what will happen. Never give a score, grade or rating. Never compare with other channels.
        - Never mention click-through rate, impressions, retention, watch time, revenue or traffic: you don't have them.
        - Don't say why something happened, unless the creator asked why. Then you may add one possible reason \
        using "might", and kind must be hypothesis.
        - kind: fact when you only restate the numbers; hypothesis when you offer a possible reason.
        """

    /// The source is the evidence lines and code's answer only.
    static func build(_ request: AskRequest) -> TeamPrompt {
        let facts = request.facts
        var lines = ["Numbers:"] + facts.evidence
        lines.append("Plain answer: \(facts.sentence)")
        let context = lines.joined(separator: "\n")
        let job = facts.asksWhy
            ? "Job: Reword the plain answer. The creator asked why: the numbers can't show it, so say that, and you may add one possible reason with \"might\"."
            : "Job: Reword the plain answer. Don't say why it happened."
        return TeamPrompt(
            context: context,
            prompt: "Question from the creator: \(request.question)\n\(context)\n\n\(job)"
        )
    }
}

/// Code's checks on the Analyst's wording, whichever engine wrote it.
nonisolated enum AskHonesty {

    static let maximumLength = 400

    /// Words that give a cause. Without a Hypothesis label they're a guess
    /// dressed as a fact.
    static let causal = [
        "because", "due to", "thanks to", "caused", "led to", "drove", "driven by", "helped", "hurt",
        "the reason", "might", "may have", "could be", "probably", "likely", "as a result",
    ]

    /// Words that turn counts into a score.
    static let scoring = ["score", "rating", "grade", "/10", "out of 10", "out of 100"]

    /// The wording as shown, or nil when it can't be shown honestly (code's
    /// own sentence is shown then).
    static func wording(
        text: String, modelKind: InsightKind, request: AskRequest, prompt: TeamPrompt
    ) -> AskWording? {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, text.count <= maximumLength else { return nil }
        let lowered = " \(text.lowercased().replacingOccurrences(of: "\u{2019}", with: "'")) "
        if AskRouter.missingMetrics.contains(where: { $0.keywords.contains(where: lowered.contains) }) { return nil }
        if scoring.contains(where: lowered.contains) { return nil }
        if AskRouter.predicting.contains(where: lowered.contains) { return nil }
        if AskRouter.otherChannels.contains(where: lowered.contains) { return nil }
        // Every number, written as digits or words, must come from code.
        let source = TeamHonesty.normalized(prompt.context)
        guard TeamHonesty.unsupportedNumbers(in: StandupHonesty.digits(text), source: source).isEmpty else { return nil }

        let facts = request.facts
        let offersReason = modelKind == .hypothesis || causal.contains(where: lowered.contains)
        if offersReason {
            // A reason is only allowed when the creator asked for one.
            guard facts.asksWhy else { return nil }
            return AskWording(kind: .hypothesis, confidence: .exploratory, text: text)
        }
        // Restating code's numbers: code's label, never surer.
        return AskWording(kind: facts.kind, confidence: facts.confidence, text: text)
    }
}
