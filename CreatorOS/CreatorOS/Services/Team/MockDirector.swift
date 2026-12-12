//
//  MockDirector.swift
//  CreatorOS
//
//  Sample Director shots for previews and debug builds without Apple
//  Intelligence, built from the real beats and labeled honestly. Screens
//  mark them as samples.
//

import Foundation

nonisolated extension MockTeamEngine {

    func direct(_ request: DirectorRequest) -> AsyncThrowingStream<DraftEvent, Error> {
        let delay = wordDelay
        let built = DirectorPrompt.build(request, level: 0)
        let beats = request.context.beats
        let lines = DirectorText.lines(for: Self.sampleShots(for: beats), beats: beats)
        let evidence = built.context.split(separator: "\n")
            .first { $0.hasPrefix("Channel Memory (Format)") }
            .map { [String($0)] } ?? []
        let label = TeamHonesty.label(
            kind: .recommendation, confidence: .medium, evidence: evidence,
            body: lines.map { Shot(parsing: $0).description }.joined(separator: "\n"),
            sourceText: built.context
        )

        return AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    var shown: [String] = []
                    for line in lines {
                        if delay > .zero { try await Task.sleep(for: delay * 6) }
                        try Task.checkCancellation()
                        shown.append(line)
                        continuation.yield(.partial(PartialDraft(
                            teammate: .director, target: .shotList,
                            kind: label.kind, confidence: label.confidence, evidence: label.evidence,
                            body: shown.joined(separator: "\n")
                        )))
                    }
                    if !lines.isEmpty {
                        continuation.yield(.completed(NewContribution(
                            roomID: request.roomID, author: .director,
                            kind: label.kind, confidence: label.confidence, evidence: label.evidence,
                            body: lines.joined(separator: "\n"), target: .shotList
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

    /// A-roll for every beat, plus a screen recording when the beat talks
    /// about something on a screen, otherwise a B-roll cutaway.
    private static func sampleShots(for beats: [ScriptBeat]) -> [(beat: Int, kind: ShotKind, description: String)] {
        let screenWords = ["graph", "analytics", "screen", "app", "dashboard", "views", "edit", "timeline"]
        return beats.enumerated().flatMap { index, beat -> [(beat: Int, kind: ShotKind, description: String)] in
            let opening = beat.text.split(separator: " ").prefix(6).joined(separator: " ")
            var shots: [(beat: Int, kind: ShotKind, description: String)] = [
                (index + 1, .aRoll, "To camera, desk wide: \"\(opening)…\""),
            ]
            let words = Set(beat.text.lowercased().split { !$0.isLetter }.map(String.init))
            if let word = screenWords.first(where: words.contains) {
                shots.append((index + 1, .screenRecording, "Show the \(word) on screen while you talk"))
            } else {
                shots.append((index + 1, .bRoll, "Close-up cutaway of what this beat describes"))
            }
            return shots
        }
    }
}
