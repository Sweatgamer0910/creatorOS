//
//  MockAsk.swift
//  CreatorOS
//
//  Sample wording for "Ask about this", for previews and debug builds
//  without Apple Intelligence: code's own sentence, plus one labeled
//  possible reason when the creator asked why. Checked by the same
//  AskHonesty rules. Screens mark it as a sample.
//

import Foundation

nonisolated extension MockTeamEngine {

    func phraseAnswer(_ request: AskRequest) -> AsyncThrowingStream<AskEvent, Error> {
        let delay = wordDelay
        let prompt = AskPrompt.build(request)
        let facts = request.facts
        let text = facts.asksWhy
            ? "\(facts.sentence) The numbers can't show why. One possibility: the title might have caught people's eye."
            : facts.sentence
        let wording = AskHonesty.wording(
            text: text, modelKind: facts.asksWhy ? .hypothesis : .fact, request: request, prompt: prompt
        )

        return AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    guard let wording else { throw TeamError.noAnswer }
                    var shown = ""
                    for word in wording.text.split(separator: " ") {
                        if delay > .zero { try await Task.sleep(for: delay) }
                        try Task.checkCancellation()
                        shown += shown.isEmpty ? String(word) : " \(word)"
                        continuation.yield(.partial(shown))
                    }
                    continuation.yield(.completed(wording))
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}
