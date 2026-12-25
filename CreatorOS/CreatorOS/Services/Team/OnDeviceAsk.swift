//
//  OnDeviceAsk.swift
//  CreatorOS
//
//  "Ask about this" on the on-device model. Code has already answered
//  (AskFacts); the model rewords that one answer in a request small enough
//  for the context window, and AskHonesty checks it.
//

import Foundation
import FoundationModels

@available(iOS 26, *)
@Generable
nonisolated struct AskAnswerDraft {
    @Guide(description: "fact when it only restates the numbers; hypothesis when it offers a possible reason.")
    var kind: Kind

    @Guide(description: "The answer, one or two short plain sentences, numbers and dates copied exactly.")
    var text: String

    @Generable
    enum Kind {
        case fact, hypothesis
    }
}

@available(iOS 26, *)
extension OnDeviceTeamEngine {

    func phraseAnswer(_ request: AskRequest) -> AsyncThrowingStream<AskEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    try await wordAnswer(request, continuation: continuation)
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    private func wordAnswer(
        _ request: AskRequest,
        continuation: AsyncThrowingStream<AskEvent, Error>.Continuation
    ) async throws {
        let availability = availability
        guard availability.isReady else { throw TeamError.unavailable(availability) }
        let (final, built) = try await TeamGeneration.generate(
            AskAnswerDraft.self,
            instructions: AskPrompt.instructions,
            levels: AskPrompt.levels,
            build: { _ in AskPrompt.build(request) }
        ) { partial, _ in
            if let text = partial.text, !text.isEmpty {
                continuation.yield(.partial(text))
            }
        }
        guard let wording = AskHonesty.wording(
            text: final.text,
            modelKind: final.kind == .hypothesis ? .hypothesis : .fact,
            request: request,
            prompt: built
        ) else { throw TeamError.noAnswer }
        continuation.yield(.completed(wording))
    }
}
