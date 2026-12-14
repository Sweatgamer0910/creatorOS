//
//  MockWriter.swift
//  CreatorOS
//
//  Sample Writer answers for previews and debug builds without Apple
//  Intelligence. They use the same WriterPrompt context and TeamHonesty
//  rules as the real engine, and screens label them as samples.
//

import Foundation

nonisolated extension MockTeamEngine {

    func write(_ request: WriterRequest) -> AsyncThrowingStream<DraftEvent, Error> {
        let delay = wordDelay
        let built = WriterPrompt.build(request, level: 0)
        let answer = Self.writerAnswer(for: request, context: built.context)
        return AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    let label = TeamHonesty.writerLabel(
                        task: request.task,
                        kind: answer.kind,
                        confidence: answer.confidence,
                        evidence: answer.evidence,
                        body: answer.bodies.joined(separator: "\n"),
                        sourceText: built.context
                    )
                    var partial = PartialDraft(
                        teammate: .writer,
                        target: request.task.target,
                        kind: label.kind,
                        confidence: label.confidence,
                        evidence: label.evidence,
                        body: ""
                    )
                    // Stream every proposal into one place, line by line.
                    for (index, body) in answer.bodies.enumerated() {
                        if index > 0 { partial.body += "\n" }
                        var line = ""
                        for word in body.split(separator: " ") {
                            if delay > .zero { try await Task.sleep(for: delay) }
                            try Task.checkCancellation()
                            line += line.isEmpty ? String(word) : " \(word)"
                            continuation.yield(.partial(partial.with(lastLine: line)))
                        }
                        partial = partial.with(lastLine: line)
                    }
                    for body in answer.bodies {
                        continuation.yield(.completed(NewContribution(
                            roomID: request.roomID,
                            author: .writer,
                            kind: label.kind,
                            confidence: label.confidence,
                            evidence: label.evidence,
                            body: body,
                            target: request.task.target
                        )))
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    private struct WriterAnswer {
        var kind: InsightKind = .recommendation
        var confidence: InsightConfidence = .medium
        var evidence: [String]
        var bodies: [String]
    }

    private static func writerAnswer(for request: WriterRequest, context: String) -> WriterAnswer {
        // Cite the voice line exactly as the context shows it, when there is one.
        let voice = context.split(separator: "\n")
            .first { $0.hasPrefix("Channel Memory (Voice)") }
            .map(String.init)
        let evidence = voice.map { [$0] } ?? []

        switch request.task {
        case .outline(let section):
            return WriterAnswer(evidence: evidence, bodies: [outline(for: section)])
        case .nextBeat(let section):
            return WriterAnswer(evidence: evidence, bodies: [nextBeat(for: section)])
        case .alternateHooks:
            return WriterAnswer(evidence: evidence, bodies: [
                "I didn't miss a single day. I almost quit on most of them.",
                "Here's what a month of daily uploads actually did. Not what I hoped.",
                "Every creator says post more. So I did, every day, and kept the receipts.",
            ])
        case .tighten(_, let paragraph):
            return WriterAnswer(evidence: evidence, bodies: [tightened(paragraph)])
        case .pacingNote(let section):
            let text = request.context.text(of: section)
            let seconds = Int((Double(Script.wordCount(of: text)) / 150 * 60).rounded())
            return WriterAnswer(
                kind: .recommendation, confidence: .exploratory, evidence: [],
                bodies: ["About \(seconds) seconds read aloud, as an estimate. The middle restates the opening; cut the repeat so it reaches the turn sooner."]
            )
        case .payoffNote:
            return WriterAnswer(
                kind: .hypothesis, confidence: .exploratory, evidence: [],
                bodies: ["Partly. The hook promises the graph that made you stop, but the outro never shows it again. Bring it back for the last line."]
            )
        case .fixLine(_, let line, _):
            return WriterAnswer(evidence: evidence, bodies: [fixed(line)])
        case .matchStyle(let section, _):
            let text = request.context.text(of: section)
            return WriterAnswer(evidence: evidence, bodies: [RuleTightener.tighten(text).text])
        }
    }

    private static func outline(for section: ScriptSection) -> String {
        switch section {
        case .hook:
            "- Open on the result, no words\n- One line that names the cost\n- Promise what they'll see"
        case .intro:
            "- Why I tried it\n- The one rule I set\n- What I expected to happen"
        case .body:
            "- Week one: the easy part\n- Week two: where it slipped\n- What the graph actually shows\n- What I'd keep"
        case .outro:
            "- Back to the opening graph\n- The one thing I'd tell you to try\n- Where to go next"
        }
    }

    private static func nextBeat(for section: ScriptSection) -> String {
        switch section {
        case .hook: "Not because it failed. Because of what it cost."
        case .intro: "So I made one rule: upload every day, no matter how rough it looked."
        case .body: "Then week two happened, and the rough ones started outperforming the polished ones."
        case .outro: "If you try this, try it for a week first. You'll know by day four."
        }
    }

    /// A flagged sentence without its filler opener or stock phrase.
    private static func fixed(_ line: String) -> String {
        var words = line.split(separator: " ").map(String.init)
        let normalized = GenericLines.normalize(line)
        if let opener = GenericLines.fillerOpeners.first(where: { normalized.hasPrefix($0 + " ") }) {
            words.removeFirst(min(words.count, opener.split(separator: " ").count))
        }
        var result = words.joined(separator: " ")
        for phrase in GenericLines.stockPhrases {
            if let range = result.range(of: phrase, options: .caseInsensitive) { result.removeSubrange(range) }
        }
        let trimmed = result.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        guard !trimmed.isEmpty else { return "Here's the part that surprised me." }
        return trimmed.prefix(1).uppercased() + trimmed.dropFirst() + "."
    }

    /// Drops filler words, the way a quick tightening pass would.
    private static func tightened(_ paragraph: String) -> String {
        let filler: Set<String> = ["really", "just", "very", "actually", "basically", "literally", "honestly"]
        let words = paragraph.split(whereSeparator: \.isWhitespace)
        let kept = words.filter { !filler.contains($0.lowercased().trimmingCharacters(in: .punctuationCharacters)) }
        let result = kept.joined(separator: " ")
        return result.isEmpty ? paragraph : result
    }
}

private nonisolated extension PartialDraft {
    /// The same draft with its last line replaced by `line`.
    func with(lastLine line: String) -> PartialDraft {
        var copy = self
        var lines = body.components(separatedBy: "\n")
        if lines.isEmpty { lines = [""] }
        lines[lines.count - 1] = line
        copy.body = lines.joined(separator: "\n")
        return copy
    }
}
