//
//  MockProducer.swift
//  CreatorOS
//
//  Sample standup wording for previews and debug builds without Apple
//  Intelligence. Built from the real rows and checked by the same
//  StandupHonesty rules. Screens mark it as a sample.
//

import Foundation

nonisolated extension MockTeamEngine {

    func phraseStandup(_ request: StandupRequest) -> AsyncThrowingStream<StandupEvent, Error> {
        let delay = wordDelay
        let level = StandupPrompt.levels.lowerBound
        let built = StandupPrompt.build(request, level: level)
        let rows = Array(request.rows.prefix(StandupPrompt.rowLimit(for: level)))
        let opening = Self.sampleOpening(for: request.rows)
        let evidence = built.context.split(separator: "\n").prefix(2).map(String.init)
        let phrasing = StandupHonesty.phrasing(
            opening: opening, kind: .fact, confidence: .high, evidence: evidence,
            phrased: rows.enumerated().compactMap { index, row in
                Self.sampleLine(for: row).map { (index + 1, $0) }
            },
            request: request, prompt: built, level: level
        )

        return AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    guard !request.rows.isEmpty else { throw TeamError.noAnswer }
                    var shown = ""
                    for word in opening.split(separator: " ") {
                        if delay > .zero { try await Task.sleep(for: delay) }
                        try Task.checkCancellation()
                        shown += shown.isEmpty ? String(word) : " \(word)"
                        continuation.yield(.partial(opening: shown))
                    }
                    continuation.yield(.completed(phrasing))
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    private static func sampleOpening(for rows: [StandupRow]) -> String {
        let count = { (section: StandupRow.Section) in rows.filter { $0.section == section }.count }
        var parts: [String] = []
        let due = count(.due)
        if due > 0 { parts.append(due == 1 ? "one video is due soon" : "\(due) videos are due soon") }
        let stuck = count(.stuck)
        if stuck > 0 { parts.append(stuck == 1 ? "one room has gone quiet" : "\(stuck) rooms have gone quiet") }
        let drafted = count(.drafted)
        if drafted > 0 { parts.append("the team left drafts in \(drafted == 1 ? "one room" : "\(drafted) rooms")") }
        guard !parts.isEmpty else { return "A quiet day." }
        let sentence = parts.formatted(.list(type: .and))
        return sentence.prefix(1).uppercased() + sentence.dropFirst() + "."
    }

    /// Due rows already say it all; the sample only adds a line where
    /// there's something to suggest.
    private static func sampleLine(for row: StandupRow) -> String? {
        let facts = row.detail.components(separatedBy: " · ")
        switch row.section {
        case .due:
            return nil
        case .stuck:
            return "Open it and pick the next small step."
        case .drafted:
            return "New from the \(facts.first ?? "team"), ready when you are."
        }
    }
}
