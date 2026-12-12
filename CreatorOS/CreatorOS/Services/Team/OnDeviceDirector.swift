//
//  OnDeviceDirector.swift
//  CreatorOS
//
//  The Director's shot suggestions on the on-device model: one section of
//  the script per request, beats numbered by code, sized by PromptBudget.
//

import Foundation
import FoundationModels

@available(iOS 26, *)
@Generable
nonisolated struct ShotListDraft {
    @Guide(description: "Exact prompt lines these shots rest on. Empty if none.", .maximumCount(3))
    var evidence: [String]

    @Guide(description: "recommendation for suggested shots.")
    var kind: DraftContribution.Kind

    @Guide(description: "high only when the script directly calls for it; exploratory when unsure.")
    var confidence: DraftContribution.Confidence

    @Guide(description: "Shots in beat order, one to three per beat.", .maximumCount(16))
    var shots: [ShotDraft]
}

@available(iOS 26, *)
@Generable
nonisolated struct ShotDraft {
    @Guide(description: "The beat number exactly as given in the prompt.")
    var beat: Int

    var kind: ShotKindChoice

    @Guide(description: "The shot in one short line.")
    var description: String

    @Generable
    enum ShotKindChoice {
        case aRoll, bRoll, screenRecording

        var shotKind: ShotKind {
            switch self {
            case .aRoll: .aRoll
            case .bRoll: .bRoll
            case .screenRecording: .screenRecording
            }
        }
    }
}

@available(iOS 26, *)
extension OnDeviceTeamEngine {

    func direct(_ request: DirectorRequest) -> AsyncThrowingStream<DraftEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    try await planShots(request, continuation: continuation)
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    private func planShots(
        _ request: DirectorRequest,
        continuation: AsyncThrowingStream<DraftEvent, Error>.Continuation
    ) async throws {
        let availability = availability
        guard availability.isReady else { throw TeamError.unavailable(availability) }
        guard let built = try await PromptBudget.fittingPrompt(
            instructions: DirectorPrompt.instructions,
            schema: ShotListDraft.generationSchema,
            levels: DirectorPrompt.levels,
            build: { DirectorPrompt.build(request, level: $0) }
        ) else { throw TeamError.tooLong }

        let beats = request.context.beats
        let session = LanguageModelSession(instructions: DirectorPrompt.instructions)
        let stream = session.streamResponse(to: built.prompt, generating: ShotListDraft.self)

        for try await snapshot in stream {
            let shots = (snapshot.content.shots ?? []).compactMap { shot -> (beat: Int, kind: ShotKind, description: String)? in
                guard let beat = shot.beat, let kind = shot.kind, let description = shot.description else { return nil }
                return (beat, kind.shotKind, description)
            }
            guard !shots.isEmpty else { continue }
            continuation.yield(.partial(PartialDraft(
                teammate: .director, target: .shotList, evidence: [],
                body: DirectorText.lines(for: shots, beats: beats).joined(separator: "\n")
            )))
        }

        let final = try await stream.collect().content
        let lines = DirectorText.lines(
            for: final.shots.map { ($0.beat, $0.kind.shotKind, $0.description) },
            beats: beats
        )
        guard !lines.isEmpty else { throw TeamError.noAnswer }
        // Numbers in the lines are beat labels code wrote; check only the
        // model's own descriptions.
        let descriptions = lines.map { Shot(parsing: $0).description }.joined(separator: "\n")
        let label = TeamHonesty.label(
            kind: final.kind.insightKind, confidence: final.confidence.insightConfidence,
            evidence: final.evidence, body: descriptions, sourceText: built.context
        )
        continuation.yield(.completed(NewContribution(
            roomID: request.roomID, author: .director,
            kind: label.kind == .fact ? .recommendation : label.kind,
            confidence: label.confidence, evidence: label.evidence,
            body: lines.joined(separator: "\n"), target: .shotList
        )))
    }
}
