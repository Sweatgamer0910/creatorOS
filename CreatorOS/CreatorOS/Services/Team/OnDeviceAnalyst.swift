//
//  OnDeviceAnalyst.swift
//  CreatorOS
//
//  The Analyst's lessons on the on-device model. Code has already done the
//  math; the model only words up to three lessons from those lines, sized
//  by PromptBudget and checked by AnalystHonesty.
//

import Foundation
import FoundationModels

@available(iOS 26, *)
@Generable
nonisolated struct LessonsDraft {
    @Guide(description: "One to three short lessons for the next video.", .count(1...3))
    var lessons: [LessonDraft]
}

@available(iOS 26, *)
@Generable
nonisolated struct LessonDraft {
    @Guide(description: "Exact prompt lines this lesson rests on.", .maximumCount(3))
    var evidence: [String]

    @Guide(description: "fact restates a line; pattern needs several videos; recommendation is what to try; hypothesis is a guess about why.")
    var kind: DraftContribution.Kind

    @Guide(description: "high only when the lines directly show it; exploratory when unsure.")
    var confidence: DraftContribution.Confidence

    @Guide(description: "The lesson, one or two plain sentences.")
    var text: String
}

@available(iOS 26, *)
extension OnDeviceTeamEngine {

    func analyze(_ request: AnalystRequest) -> AsyncThrowingStream<LessonEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    try await writeLessons(request, continuation: continuation)
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    private func writeLessons(
        _ request: AnalystRequest,
        continuation: AsyncThrowingStream<LessonEvent, Error>.Continuation
    ) async throws {
        let availability = availability
        guard availability.isReady else { throw TeamError.unavailable(availability) }
        guard let built = try await PromptBudget.fittingPrompt(
            instructions: AnalystPrompt.instructions,
            schema: LessonsDraft.generationSchema,
            levels: AnalystPrompt.levels,
            build: { AnalystPrompt.build(request, level: $0) }
        ) else { throw TeamError.tooLong }

        let session = LanguageModelSession(instructions: AnalystPrompt.instructions)
        let stream = session.streamResponse(to: built.prompt, generating: LessonsDraft.self)
        for try await snapshot in stream {
            if let text = snapshot.content.lessons?.last?.text, !text.isEmpty {
                continuation.yield(.partial(text))
            }
        }

        let final = try await stream.collect().content
        let checked = final.lessons.compactMap { draft in
            AnalystHonesty.lesson(
                text: draft.text,
                kind: draft.kind.insightKind,
                confidence: draft.confidence.insightConfidence,
                evidence: draft.evidence,
                context: request.context,
                prompt: built
            )
        }
        let lessons = AnalystHonesty.distinct(checked, saved: request.context.savedLessons)
        guard !lessons.isEmpty else { throw TeamError.noAnswer }
        for lesson in lessons {
            continuation.yield(.completed(lesson))
        }
    }
}
