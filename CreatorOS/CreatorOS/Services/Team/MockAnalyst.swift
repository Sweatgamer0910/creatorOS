//
//  MockAnalyst.swift
//  CreatorOS
//
//  Sample Analyst lessons for previews and debug builds without Apple
//  Intelligence. Built from the real comparison lines and checked by the
//  same AnalystHonesty rules. Screens mark them as samples.
//

import Foundation

nonisolated extension MockTeamEngine {

    func analyze(_ request: AnalystRequest) -> AsyncThrowingStream<LessonEvent, Error> {
        let delay = wordDelay
        let built = AnalystPrompt.build(request, level: 0)
        let lessons = AnalystHonesty.distinct(
            Self.sampleLessons(for: request.context).compactMap { sample in
                AnalystHonesty.lesson(
                    text: sample.text, kind: sample.kind, confidence: sample.confidence,
                    evidence: sample.evidence, context: request.context, prompt: built
                )
            },
            saved: request.context.savedLessons
        )

        return AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    guard !lessons.isEmpty else { throw TeamError.noAnswer }
                    for lesson in lessons {
                        var shown = ""
                        for word in lesson.text.split(separator: " ") {
                            if delay > .zero { try await Task.sleep(for: delay) }
                            try Task.checkCancellation()
                            shown += shown.isEmpty ? String(word) : " \(word)"
                            continuation.yield(.partial(shown))
                        }
                        continuation.yield(.completed(lesson))
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    private static func sampleLessons(
        for context: AnalystContext
    ) -> [(kind: InsightKind, confidence: InsightConfidence, evidence: [String], text: String)] {
        guard let views = context.comparisons.first(where: { $0.metric == .views }) else { return [] }
        let viewsLine = AnalystText.line(for: views)
        let above = (views.difference ?? 0) > 0
        var lessons: [(InsightKind, InsightConfidence, [String], String)] = [
            (.fact, .high, [viewsLine],
             above
                ? "This one beat your recent average in its first week."
                : "This one came in under your recent average in its first week."),
            (.hypothesis, .exploratory, [],
             above
                ? "The title names a concrete result up front. That might be part of why it travelled further early."
                : "The title describes the topic rather than a result. That might be part of why it started slower."),
        ]
        if let comments = context.comparisons.first(where: { $0.metric == .comments }),
           (comments.difference ?? 0) > 0 {
            lessons.append((.recommendation, .medium, [AnalystText.line(for: comments)],
                            "People had more to say here than usual. Ask a direct question near the end of the next video and see if that holds."))
        }
        return lessons
    }
}
