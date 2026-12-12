//
//  OnDeviceWriter.swift
//  CreatorOS
//
//  The Writer's Script Studio jobs on the on-device model. Each job is one
//  fresh session with no tools: the prompt carries everything, and it's
//  measured in tokens before sending (PromptBudget). If it doesn't fit,
//  it's rebuilt with less context (WriterPrompt levels) and measured again.
//

import Foundation
import FoundationModels

/// Three hooks in one answer, labeled like every contribution. Evidence
/// comes first so the labels are judged against it.
@available(iOS 26, *)
@Generable
nonisolated struct HookAlternatives {
    @Guide(description: "Exact Channel Memory or Brief lines these rest on. Empty if none.", .maximumCount(3))
    var evidence: [String]

    @Guide(description: "recommendation for drafted hooks.")
    var kind: DraftContribution.Kind

    @Guide(description: "high only when the prompt directly supports it; exploratory when unsure.")
    var confidence: DraftContribution.Confidence

    @Guide(description: "Three different hooks, one or two sentences each.", .count(3))
    var hooks: [String]
}

@available(iOS 26, *)
extension OnDeviceTeamEngine {

    func write(_ request: WriterRequest) -> AsyncThrowingStream<DraftEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    try await runWriter(request, continuation: continuation)
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    private func runWriter(
        _ request: WriterRequest,
        continuation: AsyncThrowingStream<DraftEvent, Error>.Continuation
    ) async throws {
        let availability = availability
        guard availability.isReady else { throw TeamError.unavailable(availability) }

        if request.task == .alternateHooks {
            try await writeHooks(request, continuation: continuation)
        } else {
            try await writeOne(request, continuation: continuation)
        }
    }

    private func writeOne(
        _ request: WriterRequest,
        continuation: AsyncThrowingStream<DraftEvent, Error>.Continuation
    ) async throws {
        // On device, or on Private Cloud Compute when enabled (TeamGeneration).
        let (final, built) = try await TeamGeneration.generate(
            DraftContribution.self,
            instructions: WriterPrompt.instructions,
            levels: WriterPrompt.levels,
            build: { WriterPrompt.build(request, level: $0) }
        ) { partialContent, built in
            let partial = partialContent
            continuation.yield(.partial(Self.writerPartial(
                request: request,
                evidence: partial.evidence ?? [],
                kind: partial.kind?.insightKind,
                confidence: partial.confidence?.insightConfidence,
                body: partial.body,
                sourceText: built.context
            )))
        }
        let body = final.body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !body.isEmpty else { throw TeamError.noAnswer }
        continuation.yield(.completed(Self.writerContribution(
            request: request,
            evidence: final.evidence,
            kind: final.kind.insightKind,
            confidence: final.confidence.insightConfidence,
            body: body,
            sourceText: built.context
        )))
    }

    private func writeHooks(
        _ request: WriterRequest,
        continuation: AsyncThrowingStream<DraftEvent, Error>.Continuation
    ) async throws {
        // On device, or on Private Cloud Compute when enabled (TeamGeneration).
        let (final, built) = try await TeamGeneration.generate(
            HookAlternatives.self,
            instructions: WriterPrompt.instructions,
            levels: WriterPrompt.levels,
            build: { WriterPrompt.build(request, level: $0) }
        ) { partialContent, built in
            let partial = partialContent
            // All three stream into one place, a hook per line.
            let lines = (partial.hooks ?? []).joined(separator: "\n")
            continuation.yield(.partial(Self.writerPartial(
                request: request,
                evidence: partial.evidence ?? [],
                kind: partial.kind?.insightKind,
                confidence: partial.confidence?.insightConfidence,
                body: partial.hooks == nil ? nil : lines,
                sourceText: built.context
            )))
        }
        let hooks = final.hooks
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard !hooks.isEmpty else { throw TeamError.noAnswer }
        for hook in hooks {
            continuation.yield(.completed(Self.writerContribution(
                request: request,
                evidence: final.evidence,
                kind: final.kind.insightKind,
                confidence: final.confidence.insightConfidence,
                body: hook,
                sourceText: built.context
            )))
        }
    }

    // MARK: Labels

    /// Labels appear only once the body has started, already honest.
    private static func writerPartial(
        request: WriterRequest,
        evidence: [String],
        kind: InsightKind?,
        confidence: InsightConfidence?,
        body: String?,
        sourceText: String
    ) -> PartialDraft {
        var draft = PartialDraft(
            teammate: .writer,
            target: request.task.target,
            evidence: TeamHonesty.verifiedEvidence(evidence, sourceText: sourceText),
            body: body ?? ""
        )
        if let kind, let confidence, let body {
            // The last word may be a number still arriving; skip it for now.
            let settled = body.split(whereSeparator: \.isWhitespace).dropLast().joined(separator: " ")
            let label = TeamHonesty.writerLabel(
                task: request.task, kind: kind, confidence: confidence,
                evidence: evidence, body: settled, sourceText: sourceText
            )
            draft.kind = label.kind
            draft.confidence = label.confidence
        }
        return draft
    }

    private static func writerContribution(
        request: WriterRequest,
        evidence: [String],
        kind: InsightKind,
        confidence: InsightConfidence,
        body: String,
        sourceText: String
    ) -> NewContribution {
        let label = TeamHonesty.writerLabel(
            task: request.task, kind: kind, confidence: confidence,
            evidence: evidence, body: body, sourceText: sourceText
        )
        return NewContribution(
            roomID: request.roomID,
            author: .writer,
            kind: label.kind,
            confidence: label.confidence,
            evidence: label.evidence,
            body: body,
            target: request.task.target
        )
    }
}
