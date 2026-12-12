//
//  OnDevicePackager.swift
//  CreatorOS
//
//  The Packager's jobs on the on-device model: five labeled title options,
//  or a thumbnail brief in words. One fresh session per job, no tools,
//  sized by PromptBudget. Every result goes through PackagingHonesty.
//

import Foundation
import FoundationModels

@available(iOS 26, *)
@Generable
nonisolated struct TitleOptionsDraft {
    @Guide(description: "Exact prompt lines these titles rest on. Empty if none.", .maximumCount(4))
    var evidence: [String]

    @Guide(description: "Five different titles in the creator's style.", .count(5))
    var options: [TitleOptionDraft]
}

@available(iOS 26, *)
@Generable
nonisolated struct TitleOptionDraft {
    @Guide(description: "The title.")
    var title: String

    @Guide(description: "One line on why: clarity, the promise, or fit with the creator's style. Never clicks or performance.")
    var reason: String

    @Guide(description: "recommendation for a suggestion; pattern if it follows their published titles; hypothesis for a guess.")
    var kind: DraftContribution.Kind

    @Guide(description: "high only when the prompt directly supports it; exploratory when unsure.")
    var confidence: DraftContribution.Confidence
}

@available(iOS 26, *)
@Generable
nonisolated struct ThumbnailBriefDraft {
    @Guide(description: "Exact prompt lines this rests on. Empty if none.", .maximumCount(3))
    var evidence: [String]

    @Guide(description: "recommendation for a suggested thumbnail.")
    var kind: DraftContribution.Kind

    @Guide(description: "high only when the prompt directly supports it; exploratory when unsure.")
    var confidence: DraftContribution.Confidence

    @Guide(description: "What's in the frame, in one short line.")
    var subject: String

    @Guide(description: "The emotion on screen, one or two words.")
    var emotion: String

    @Guide(description: "Text on the thumbnail: at most four words, or empty for none.")
    var text: String

    @Guide(description: "Two or three colors, as plain names.", .count(2...3))
    var colors: [String]
}

@available(iOS 26, *)
extension OnDeviceTeamEngine {

    func package(_ request: PackagingRequest) -> AsyncThrowingStream<DraftEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    let availability = availability
                    guard availability.isReady else { throw TeamError.unavailable(availability) }
                    switch request.task {
                    case .titles: try await writeTitles(request, continuation: continuation)
                    case .thumbnailBrief: try await writeThumbnailBrief(request, continuation: continuation)
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    private func writeTitles(
        _ request: PackagingRequest,
        continuation: AsyncThrowingStream<DraftEvent, Error>.Continuation
    ) async throws {
        guard let built = try await PromptBudget.fittingPrompt(
            instructions: PackagingPrompt.instructions,
            schema: TitleOptionsDraft.generationSchema,
            levels: PackagingPrompt.levels,
            build: { PackagingPrompt.build(request, level: $0) }
        ) else { throw TeamError.tooLong }

        let session = LanguageModelSession(instructions: PackagingPrompt.instructions)
        let stream = session.streamResponse(to: built.prompt, generating: TitleOptionsDraft.self)

        for try await snapshot in stream {
            // Titles stream in one per line; reasons and labels show on the cards.
            let titles = (snapshot.content.options ?? []).compactMap(\.title)
            guard !titles.isEmpty else { continue }
            continuation.yield(.partial(PartialDraft(
                teammate: .packager, target: .titleOptions, evidence: [], body: titles.joined(separator: "\n")
            )))
        }

        let final = try await stream.collect().content
        let options = final.options.compactMap { option in
            PackagingHonesty.titleOption(
                title: option.title, reason: option.reason,
                kind: option.kind.insightKind, confidence: option.confidence.insightConfidence,
                evidence: final.evidence, sourceText: built.context
            )
        }
        guard !options.isEmpty else { throw TeamError.noAnswer }
        for option in options {
            continuation.yield(.completed(NewContribution(
                roomID: request.roomID, author: .packager,
                kind: option.kind, confidence: option.confidence, evidence: option.evidence,
                body: option.body, target: .titleOptions
            )))
        }
    }

    private func writeThumbnailBrief(
        _ request: PackagingRequest,
        continuation: AsyncThrowingStream<DraftEvent, Error>.Continuation
    ) async throws {
        guard let built = try await PromptBudget.fittingPrompt(
            instructions: PackagingPrompt.instructions,
            schema: ThumbnailBriefDraft.generationSchema,
            levels: PackagingPrompt.levels,
            build: { PackagingPrompt.build(request, level: $0) }
        ) else { throw TeamError.tooLong }

        let session = LanguageModelSession(instructions: PackagingPrompt.instructions)
        let stream = session.streamResponse(to: built.prompt, generating: ThumbnailBriefDraft.self)

        for try await snapshot in stream {
            let partial = snapshot.content
            guard let subject = partial.subject else { continue }
            let body = PackagingText.thumbnailBody(
                subject: subject,
                emotion: partial.emotion ?? "",
                words: PackagingText.thumbnailWords(partial.text ?? ""),
                colors: partial.colors ?? []
            )
            continuation.yield(.partial(PartialDraft(
                teammate: .packager, target: .thumbnail,
                evidence: TeamHonesty.verifiedEvidence(partial.evidence ?? [], sourceText: built.context),
                body: body
            )))
        }

        let final = try await stream.collect().content
        let subject = PackagingHonesty.withoutClickClaims(final.subject).text
        guard !subject.isEmpty else { throw TeamError.noAnswer }
        let emotion = final.emotion.trimmingCharacters(in: .whitespacesAndNewlines)
        let words = PackagingText.thumbnailWords(final.text)
        let colors = final.colors.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        let body = PackagingText.thumbnailBody(subject: subject, emotion: emotion, words: words, colors: colors)
        let label = TeamHonesty.label(
            kind: final.kind.insightKind, confidence: final.confidence.insightConfidence,
            evidence: final.evidence,
            body: PackagingText.thumbnailBody(subject: subject, emotion: emotion, words: words, colors: colors, countsWords: false),
            sourceText: built.context
        )
        continuation.yield(.completed(NewContribution(
            roomID: request.roomID, author: .packager,
            kind: label.kind, confidence: label.confidence, evidence: label.evidence,
            body: body, target: .thumbnail
        )))
    }
}
