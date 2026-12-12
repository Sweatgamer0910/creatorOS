//
//  MockPackager.swift
//  CreatorOS
//
//  Sample Packager answers for previews and debug builds without Apple
//  Intelligence. Built from the real request context and passed through
//  PackagingHonesty, like the on-device answers. Screens label them as
//  samples.
//

import Foundation

nonisolated extension MockTeamEngine {

    func package(_ request: PackagingRequest) -> AsyncThrowingStream<DraftEvent, Error> {
        let delay = wordDelay
        let built = PackagingPrompt.build(request, level: 0)
        let proposals = Self.samplePackaging(for: request, context: built.context)
        let streamed = request.task == .titles
            ? proposals.map { PackagingText.title(from: $0.body) }.joined(separator: "\n")
            : proposals.first?.body ?? ""

        return AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    var partial = PartialDraft(teammate: .packager, target: request.task.target, evidence: [], body: "")
                    for token in streamed.split(separator: " ", omittingEmptySubsequences: false) {
                        if delay > .zero { try await Task.sleep(for: delay) }
                        try Task.checkCancellation()
                        partial.body += partial.body.isEmpty ? String(token) : " \(token)"
                        continuation.yield(.partial(partial))
                    }
                    for proposal in proposals {
                        continuation.yield(.completed(NewContribution(
                            roomID: request.roomID, author: .packager,
                            kind: proposal.kind, confidence: proposal.confidence, evidence: proposal.evidence,
                            body: proposal.body, target: request.task.target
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

    private struct Proposal {
        let body: String
        let kind: InsightKind
        let confidence: InsightConfidence
        let evidence: [String]
    }

    private static func samplePackaging(for request: PackagingRequest, context: String) -> [Proposal] {
        let lines = context.split(separator: "\n").map(String.init)
        let voice = lines.first { $0.hasPrefix("Channel Memory (Voice)") }
        let pastTitle = lines.first { $0.hasPrefix("Published title:") }
        let topic = request.context.roomTitle

        switch request.task {
        case .titles:
            let options: [(String, String, InsightKind, InsightConfidence, [String])] = [
                (topic, "It's already plain and specific, like your published titles.", .pattern, .medium, pastTitle.map { [$0] } ?? []),
                ("\(topic): the honest version", "Says what kind of video this is before anyone opens it.", .recommendation, .medium, voice.map { [$0] } ?? []),
                ("What happened when I tried it: \(topic.lowercased())", "Leads with the outcome, which the brief promises.", .recommendation, .exploratory, []),
                ("I wasn't ready for this", "A teaser with no topic in it; it might not fit your direct style.", .hypothesis, .exploratory, []),
                // Shows the filter at work: the click claim is removed in code.
                ("\(topic), start to finish", "Promises the whole process. This will get more clicks.", .recommendation, .high, []),
            ]
            return options.compactMap { title, reason, kind, confidence, evidence in
                guard let option = PackagingHonesty.titleOption(
                    title: title, reason: reason, kind: kind, confidence: confidence,
                    evidence: evidence, sourceText: context
                ) else { return nil }
                return Proposal(body: option.body, kind: option.kind, confidence: option.confidence, evidence: option.evidence)
            }

        case .thumbnailBrief:
            let subject = "You at the desk, holding up the finished result"
            let emotion = "Relieved, a little tired"
            let words = PackagingText.thumbnailWords("it actually worked out fine")
            let colors = ["Warm amber", "Deep navy"]
            let body = PackagingText.thumbnailBody(subject: subject, emotion: emotion, words: words, colors: colors)
            let evidence = voice.map { [$0] } ?? []
            let label = TeamHonesty.label(
                kind: .recommendation, confidence: .medium, evidence: evidence,
                body: PackagingText.thumbnailBody(subject: subject, emotion: emotion, words: words, colors: colors, countsWords: false),
                sourceText: context
            )
            return [Proposal(body: body, kind: label.kind, confidence: label.confidence, evidence: label.evidence)]
        }
    }
}
