//
//  OnDeviceResearcher.swift
//  CreatorOS
//
//  The Researcher's jobs on the on-device model. One fresh session per job,
//  no tools and no network: the prompt (ResearchPrompt) carries the idea,
//  Channel Memory, published titles and research notes, sized to fit by
//  PromptBudget.
//

import Foundation
import FoundationModels

/// A brief, labeled as it's written. Evidence and labels come first; the
/// parts stream in after, in reading order.
@available(iOS 26, *)
@Generable
nonisolated struct ResearchBriefDraft {
    @Guide(description: "Exact prompt lines this brief rests on. Empty if none.", .maximumCount(4))
    var evidence: [String]

    @Guide(description: "recommendation for a suggested brief.")
    var kind: DraftContribution.Kind

    @Guide(description: "high only when the prompt directly supports it; exploratory when unsure.")
    var confidence: DraftContribution.Confidence

    @Guide(description: "The angle: what makes this take on the idea worth watching. One sentence.")
    var angle: String

    @Guide(description: "The one question a viewer comes to this video with.")
    var viewerQuestion: String

    @Guide(description: "Published titles that already cover similar ground, copied exactly. Empty if none.", .maximumCount(3))
    var alreadyCovered: [String]

    @Guide(description: "Talking points for the video, short.", .count(3...5))
    var talkingPoints: [String]

    @Guide(description: "Questions only the creator can answer.", .count(1...3))
    var openQuestions: [String]
}

@available(iOS 26, *)
extension OnDeviceTeamEngine {

    func research(_ request: ResearchRequest) -> AsyncThrowingStream<DraftEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    let availability = availability
                    guard availability.isReady else { throw TeamError.unavailable(availability) }
                    switch request.task {
                    case .brief: try await researchBrief(request, continuation: continuation)
                    case .summarizeNotes: try await summarizeNotes(request, continuation: continuation)
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    private func researchBrief(
        _ request: ResearchRequest,
        continuation: AsyncThrowingStream<DraftEvent, Error>.Continuation
    ) async throws {
        let pastTitles = request.context.pastTitles
        // On device, or on Private Cloud Compute when enabled (TeamGeneration).
        let (final, built) = try await TeamGeneration.generate(
            ResearchBriefDraft.self,
            instructions: ResearchPrompt.instructions,
            levels: ResearchPrompt.levels,
            build: { ResearchPrompt.build(request, level: $0) }
        ) { partialContent, built in
            let partial = partialContent
            let parts = BriefParts(
                angle: partial.angle ?? "",
                viewerQuestion: partial.viewerQuestion ?? "",
                alreadyCovered: BriefParts.verifiedTitles(partial.alreadyCovered ?? [], from: pastTitles),
                talkingPoints: partial.talkingPoints ?? [],
                openQuestions: partial.openQuestions ?? []
            )
            // Nothing to show until the angle has started.
            guard partial.angle != nil else { return }
            let body = parts.body(hasPastTitles: !pastTitles.isEmpty)
            var draft = PartialDraft(
                teammate: .researcher,
                target: .brief,
                evidence: TeamHonesty.verifiedEvidence(partial.evidence ?? [], sourceText: built.context),
                body: body
            )
            if let kind = partial.kind, let confidence = partial.confidence {
                let settled = body.split(whereSeparator: \.isWhitespace).dropLast().joined(separator: " ")
                let label = TeamHonesty.label(
                    kind: kind.insightKind, confidence: confidence.insightConfidence,
                    evidence: partial.evidence ?? [], body: settled, sourceText: built.context
                )
                draft.kind = label.kind
                draft.confidence = label.confidence
            }
            continuation.yield(.partial(draft))
        }
        let parts = BriefParts(
            angle: final.angle,
            viewerQuestion: final.viewerQuestion,
            alreadyCovered: BriefParts.verifiedTitles(final.alreadyCovered, from: pastTitles),
            talkingPoints: final.talkingPoints,
            openQuestions: final.openQuestions
        ).cleaned()
        guard !parts.angle.isEmpty || !parts.talkingPoints.isEmpty else { throw TeamError.noAnswer }
        let body = parts.body(hasPastTitles: !pastTitles.isEmpty)
        let label = TeamHonesty.label(
            kind: final.kind.insightKind, confidence: final.confidence.insightConfidence,
            evidence: final.evidence, body: body, sourceText: built.context
        )
        continuation.yield(.completed(NewContribution(
            roomID: request.roomID, author: .researcher,
            kind: label.kind, confidence: label.confidence, evidence: label.evidence,
            body: body, target: .brief
        )))
    }

    private func summarizeNotes(
        _ request: ResearchRequest,
        continuation: AsyncThrowingStream<DraftEvent, Error>.Continuation
    ) async throws {
        // On device, or on Private Cloud Compute when enabled (TeamGeneration).
        let (final, built) = try await TeamGeneration.generate(
            DraftContribution.self,
            instructions: ResearchPrompt.instructions,
            levels: ResearchPrompt.levels,
            build: { ResearchPrompt.build(request, level: $0) }
        ) { partialContent, built in
            let partial = partialContent
            var draft = PartialDraft(
                teammate: .researcher,
                target: .researchNotes,
                evidence: TeamHonesty.verifiedEvidence(partial.evidence ?? [], sourceText: built.context),
                body: partial.body ?? ""
            )
            if let kind = partial.kind, let confidence = partial.confidence, let body = partial.body {
                let settled = body.split(whereSeparator: \.isWhitespace).dropLast().joined(separator: " ")
                let label = TeamHonesty.label(
                    kind: kind.insightKind, confidence: confidence.insightConfidence,
                    evidence: partial.evidence ?? [], body: settled, sourceText: built.context
                )
                draft.kind = label.kind
                draft.confidence = label.confidence
            }
            continuation.yield(.partial(draft))
        }
        guard !final.body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw TeamError.noAnswer }
        let request = DraftRequest(teammate: .researcher, roomID: request.roomID, target: .researchNotes)
        continuation.yield(.completed(final.newContribution(for: request, sourceText: built.context)))
    }
}
