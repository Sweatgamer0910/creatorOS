//
//  OnDeviceProducer.swift
//  CreatorOS
//
//  The Producer phrases Home's standup on the on-device model. Code has
//  already decided every row; the model only words them, sized by
//  PromptBudget, and StandupHonesty checks the result.
//

import Foundation
import FoundationModels

@available(iOS 26, *)
@Generable
nonisolated struct StandupDraft {
    @Guide(description: "Exact row lines the opening relies on.", .maximumCount(3))
    var evidence: [String]

    @Guide(description: "fact when the opening only restates rows; recommendation when it suggests what to do first.")
    var kind: DraftContribution.Kind

    @Guide(description: "high only when the rows directly show it.")
    var confidence: DraftContribution.Confidence

    @Guide(description: "One or two short, calm sentences about today.")
    var opening: String

    @Guide(description: "Short plain lines for some rows.", .maximumCount(9))
    var rows: [StandupLineDraft]
}

@available(iOS 26, *)
@Generable
nonisolated struct StandupLineDraft {
    @Guide(description: "The row number exactly as given.")
    var row: Int

    @Guide(description: "One short line, under 20 words.")
    var text: String
}

@available(iOS 26, *)
extension OnDeviceTeamEngine {

    func phraseStandup(_ request: StandupRequest) -> AsyncThrowingStream<StandupEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    try await phrase(request, continuation: continuation)
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    private func phrase(
        _ request: StandupRequest,
        continuation: AsyncThrowingStream<StandupEvent, Error>.Continuation
    ) async throws {
        let availability = availability
        guard availability.isReady else { throw TeamError.unavailable(availability) }
        guard !request.rows.isEmpty else { throw TeamError.noAnswer }

        // PromptBudget tries levels in order; the last one built is the one
        // that fit.
        var level = StandupPrompt.levels.lowerBound
        guard let built = try await PromptBudget.fittingPrompt(
            instructions: StandupPrompt.instructions,
            schema: StandupDraft.generationSchema,
            levels: StandupPrompt.levels,
            build: { candidate in
                level = candidate
                return StandupPrompt.build(request, level: candidate)
            }
        ) else { throw TeamError.tooLong }

        let session = LanguageModelSession(instructions: StandupPrompt.instructions)
        let stream = session.streamResponse(to: built.prompt, generating: StandupDraft.self)
        for try await snapshot in stream {
            if let opening = snapshot.content.opening, !opening.isEmpty {
                continuation.yield(.partial(opening: opening))
            }
        }

        let final = try await stream.collect().content
        guard !final.opening.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw TeamError.noAnswer
        }
        continuation.yield(.completed(StandupHonesty.phrasing(
            opening: final.opening,
            kind: final.kind.insightKind,
            confidence: final.confidence.insightConfidence,
            evidence: final.evidence,
            phrased: final.rows.map { ($0.row, $0.text) },
            request: request,
            prompt: built,
            level: level
        )))
    }
}
