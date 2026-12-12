//
//  MockResearcher.swift
//  CreatorOS
//
//  Sample Researcher answers for previews and debug builds without Apple
//  Intelligence. Built from the real request context (the idea, published
//  titles, notes) and passed through the same honesty rules. Screens label
//  them as samples.
//

import Foundation

nonisolated extension MockTeamEngine {

    func research(_ request: ResearchRequest) -> AsyncThrowingStream<DraftEvent, Error> {
        let delay = wordDelay
        let built = ResearchPrompt.build(request, level: 0)
        let body: String
        let kind: InsightKind
        switch request.task {
        case .brief:
            body = Self.sampleBrief(for: request.context)
            kind = .recommendation
        case .summarizeNotes:
            body = Self.sampleSummary(of: request.context.notes)
            kind = .fact
        }
        // Cite exactly what the job rests on, as the context shows it: the
        // audience for a brief, the first note for a summary.
        let citedPrefix = request.task == .brief ? "Channel Memory (Audience)" : "Research note 1:"
        let evidence = built.context.split(separator: "\n")
            .first { $0.hasPrefix(citedPrefix) }
            .map { [String($0)] } ?? []
        let label = TeamHonesty.label(
            kind: kind, confidence: .medium, evidence: evidence, body: body, sourceText: built.context
        )

        return AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    var partial = PartialDraft(
                        teammate: .researcher, target: request.task.target,
                        kind: label.kind, confidence: label.confidence, evidence: label.evidence, body: ""
                    )
                    // Word by word, keeping the line breaks.
                    for token in body.split(separator: " ", omittingEmptySubsequences: false) {
                        if delay > .zero { try await Task.sleep(for: delay) }
                        try Task.checkCancellation()
                        partial.body += partial.body.isEmpty ? String(token) : " \(token)"
                        continuation.yield(.partial(partial))
                    }
                    continuation.yield(.completed(NewContribution(
                        roomID: request.roomID, author: .researcher,
                        kind: label.kind, confidence: label.confidence, evidence: label.evidence,
                        body: body, target: request.task.target
                    )))
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    private static func sampleBrief(for context: ResearchContext) -> String {
        let parts = BriefParts(
            angle: "Show the real result first, then how you got there, so \"\(context.ideaTitle)\" feels earned, not promised.",
            viewerQuestion: "Would this work for someone with my setup and my time?",
            alreadyCovered: relatedTitles(to: context.ideaTitle, in: context.pastTitles),
            talkingPoints: [
                "Where you started, in one honest line",
                "The one decision that changed the outcome",
                "What didn't work, shown not told",
                "What a viewer can try this week",
            ],
            openQuestions: [
                "What's the one number you're comfortable showing on screen?",
                "Is there a moment you almost gave up on this?",
            ]
        )
        return parts.body(hasPastTitles: !context.pastTitles.isEmpty)
    }

    /// Past titles sharing a meaningful word with the idea. Only real
    /// titles from the context can come back.
    private static func relatedTitles(to idea: String, in pastTitles: [String]) -> [String] {
        let stopWords: Set<String> = ["the", "and", "for", "with", "that", "this", "what", "your", "from", "every", "tried", "about", "start", "finish"]
        func words(_ text: String) -> Set<String> {
            Set(text.lowercased().split { !$0.isLetter && !$0.isNumber && $0 != "$" }
                .map(String.init)
                .filter { $0.count >= 4 && !stopWords.contains($0) })
        }
        let ideaWords = words(idea)
        return pastTitles.filter { !words($0).isDisjoint(with: ideaWords) }.prefix(3).map { $0 }
    }

    private static func sampleSummary(of notes: [ResearchNote]) -> String {
        guard !notes.isEmpty else { return "There are no research notes yet." }
        return notes.prefix(4).enumerated().map { index, note in
            let text = note.text.trimmingCharacters(in: .whitespacesAndNewlines)
            if text.isEmpty {
                return "Note \(index + 1) is only a link, and I can't open links. Paste what's in it if it matters."
            }
            let firstSentence = text.split(whereSeparator: { ".!?".contains($0) }).first.map(String.init) ?? text
            return "Note \(index + 1): \(firstSentence.trimmingCharacters(in: .whitespaces))."
        }.joined(separator: " ")
    }
}
