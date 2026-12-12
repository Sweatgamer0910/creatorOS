//
//  MockTeamEngine.swift
//  CreatorOS
//
//  Canned teammate answers for previews, and (debug builds only) for the
//  Simulator without Apple Intelligence and older iPhones. Streams word by
//  word like the real engine, and runs through the same TeamHonesty rules.
//
//  `usesSampleAnswers` is true, so screens must label these as samples.
//  Release builds never use this in place of the real engine (see
//  TeamEngines.make): without Apple Intelligence they show
//  TeamUnavailableView instead.
//

import Foundation

nonisolated struct MockTeamEngine: TeamEngine {
    /// Pause between words. Pass `.zero` for tests and static previews.
    var wordDelay: Duration = .milliseconds(45)

    var availability: TeamAvailability { .ready }
    var usesSampleAnswers: Bool { true }

    func draft(_ request: DraftRequest) -> AsyncThrowingStream<DraftEvent, Error> {
        let answer = Self.answer(for: request.teammate)
        let delay = wordDelay
        return AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    // The canned evidence stands in for what tools returned,
                    // so it's checked the same way real evidence is.
                    let sourceText = answer.evidence.joined(separator: "\n")
                    let label = TeamHonesty.label(
                        kind: answer.kind,
                        confidence: answer.confidence,
                        evidence: answer.evidence,
                        body: answer.body,
                        sourceText: sourceText
                    )
                    var partial = PartialDraft(
                        teammate: request.teammate,
                        target: request.target,
                        kind: label.kind,
                        confidence: label.confidence,
                        evidence: label.evidence,
                        body: ""
                    )
                    for word in answer.body.split(separator: " ") {
                        if delay > .zero { try await Task.sleep(for: delay) }
                        try Task.checkCancellation()
                        partial.body += partial.body.isEmpty ? String(word) : " \(word)"
                        continuation.yield(.partial(partial))
                    }
                    continuation.yield(.completed(NewContribution(
                        roomID: request.roomID,
                        author: request.teammate,
                        kind: label.kind,
                        confidence: label.confidence,
                        evidence: label.evidence,
                        body: answer.body,
                        target: request.target
                    )))
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    // MARK: Canned answers

    private struct Answer {
        let kind: InsightKind
        let confidence: InsightConfidence
        let evidence: [String]
        let body: String
    }

    /// One believable answer per teammate, grounded in SampleData so the
    /// numbers match what the rest of the sample app shows.
    private static func answer(for teammate: Teammate) -> Answer {
        switch teammate {
        case .writer:
            Answer(
                kind: .recommendation, confidence: .medium,
                evidence: ["Channel Memory (Format): 8 to 12 minutes. Cold open on the result, then rewind."],
                body: "Open on the graph with no words for a beat. Then: \"A month ago I promised a video every day. This is what it cost.\""
            )
        case .researcher:
            Answer(
                kind: .fact, confidence: .high,
                evidence: ["You uploaded 4 videos in the last 30 days."],
                body: "Before the challenge you uploaded 4 videos in 30 days. Saying that out loud makes the daily jump land."
            )
        case .packager:
            Answer(
                kind: .hypothesis, confidence: .exploratory,
                evidence: [],
                body: "\"I posted every day for a month. Here's the graph.\" It names the payoff plainly, where \"honest results\" only describes it."
            )
        case .director:
            Answer(
                kind: .recommendation, confidence: .medium,
                evidence: ["Shot: B-roll: calendar with 30 crossed-off days"],
                body: "Film the calendar shot handheld and slightly too close, so crossing off the last day feels like relief, not a checklist."
            )
        case .producer:
            Answer(
                kind: .recommendation, confidence: .high,
                evidence: ["Stage: Filming"],
                body: "You're in filming. Lock the cold open today; the rest of the shots can wait for the weekend."
            )
        case .analyst:
            Answer(
                kind: .pattern, confidence: .medium,
                evidence: ["Channel Memory (Lesson): Videos that show real numbers on screen get more comments than ones that only talk about them."],
                body: "Your videos that put real numbers on screen tend to get more comments. Show the graph, don't just describe it."
            )
        }
    }
}
