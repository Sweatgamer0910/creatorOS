//
//  OnDeviceTeamEngine.swift
//  CreatorOS
//
//  The team on Apple's on-device Foundation Model (iOS 26+). Free, private,
//  no API keys. Each draft is its own small session: one role, its
//  read-only tools, one prompt, so it fits the small context window.
//

import Foundation
import FoundationModels

/// The model's answer, labeled as it's written. Field order matters: the
/// model generates in declaration order, so evidence comes first (the
/// labels are judged against it) and the body streams in last.
@available(iOS 26, *)
@Generable
nonisolated struct DraftContribution {
    @Guide(description: "Exact lines from tool results this rests on. Empty if none.", .maximumCount(4))
    var evidence: [String]

    @Guide(description: "fact only if a tool result shows it; pattern for a trend; recommendation for advice; hypothesis for a guess.")
    var kind: Kind

    @Guide(description: "high only when the evidence directly shows it; exploratory when unsure.")
    var confidence: Confidence

    @Guide(description: "The proposal itself, under 80 words, in the creator's voice.")
    var body: String

    @Generable
    enum Kind {
        case fact, pattern, recommendation, hypothesis
    }

    @Generable
    enum Confidence {
        case high, medium, exploratory
    }
}

@available(iOS 26, *)
nonisolated extension DraftContribution.Kind {
    var insightKind: InsightKind {
        switch self {
        case .fact: .fact
        case .pattern: .pattern
        case .recommendation: .recommendation
        case .hypothesis: .hypothesis
        }
    }
}

@available(iOS 26, *)
nonisolated extension DraftContribution.Confidence {
    var insightConfidence: InsightConfidence {
        switch self {
        case .high: .high
        case .medium: .medium
        case .exploratory: .exploratory
        }
    }
}

@available(iOS 26, *)
nonisolated extension DraftContribution {
    /// The proposal to save, with labels decided by code (TeamHonesty),
    /// not by the model.
    func newContribution(for request: DraftRequest, sourceText: String) -> NewContribution {
        let label = TeamHonesty.label(
            kind: kind.insightKind,
            confidence: confidence.insightConfidence,
            evidence: evidence,
            body: body,
            sourceText: sourceText
        )
        return NewContribution(
            roomID: request.roomID,
            author: request.teammate,
            kind: label.kind,
            confidence: label.confidence,
            evidence: label.evidence,
            body: body.trimmingCharacters(in: .whitespacesAndNewlines),
            target: request.target
        )
    }
}

@available(iOS 26, *)
nonisolated struct OnDeviceTeamEngine: TeamEngine {
    let data: TeamReadOnlyData
    var usesSampleAnswers: Bool { false }

    var availability: TeamAvailability {
        switch SystemLanguageModel.default.availability {
        case .available: .ready
        case .unavailable(.deviceNotEligible): .deviceNotEligible
        case .unavailable(.appleIntelligenceNotEnabled): .appleIntelligenceOff
        case .unavailable(.modelNotReady): .modelNotReady
        // A reason added in a later iOS: treat it as temporary.
        case .unavailable: .modelNotReady
        }
    }

    func draft(_ request: DraftRequest) -> AsyncThrowingStream<DraftEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    try await run(request, continuation: continuation)
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    private func run(
        _ request: DraftRequest,
        continuation: AsyncThrowingStream<DraftEvent, Error>.Continuation
    ) async throws {
        let availability = availability
        guard availability.isReady else { throw TeamError.unavailable(availability) }

        let role = ContributorRole.role(for: request.teammate)
        let ledger = ToolLedger()
        let session = LanguageModelSession(
            tools: role.tools(data: data, ledger: ledger, request: request),
            instructions: role.instructions
        )
        let stream = session.streamResponse(
            to: role.prompt(for: request),
            generating: DraftContribution.self
        )

        for try await snapshot in stream {
            let partial = snapshot.content
            let sourceText = await ledger.text
            continuation.yield(.partial(Self.partialDraft(partial, request: request, sourceText: sourceText)))
        }

        let final = try await stream.collect().content
        guard !final.body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw TeamError.noAnswer
        }
        continuation.yield(.completed(final.newContribution(for: request, sourceText: await ledger.text)))
    }

    /// Labels show only once the model has moved past them (the body has
    /// started), so they never flicker, and they're already honest.
    private static func partialDraft(
        _ partial: DraftContribution.PartiallyGenerated,
        request: DraftRequest,
        sourceText: String
    ) -> PartialDraft {
        let evidence = partial.evidence ?? []
        let body = partial.body ?? ""
        var draft = PartialDraft(
            teammate: request.teammate,
            target: request.target,
            // Only evidence that checks out is ever shown.
            evidence: TeamHonesty.verifiedEvidence(evidence, sourceText: sourceText),
            body: body
        )
        if let kind = partial.kind, let confidence = partial.confidence, partial.body != nil {
            // The last word may be a number still being written ("3" on
            // its way to "30"), so the number check skips it until later.
            let settledBody = body.split(whereSeparator: \.isWhitespace).dropLast().joined(separator: " ")
            let label = TeamHonesty.label(
                kind: kind.insightKind,
                confidence: confidence.insightConfidence,
                evidence: evidence,
                body: settledBody,
                sourceText: sourceText
            )
            draft.kind = label.kind
            draft.confidence = label.confidence
        }
        return draft
    }
}
