//
//  AskModel.swift
//  CreatorOS
//
//  "Ask about this" (Labs) on a video's analysis or channel detail. One
//  answer card at a time, never a running chat: asking again replaces it,
//  and the last ten questions stay on this iPhone to reopen. Code answers
//  (AskRules); the Analyst may only reword (AskTask). Without Apple
//  Intelligence, or when the wording fails a check, code's own sentence is
//  the answer, and the card says so.
//

import Foundation

@Observable
@MainActor
final class AskModel {

    /// Updated by the screen when its numbers refresh.
    var subject: AskSubject
    /// The typed question.
    var draft = ""
    /// The answer card showing.
    private(set) var shown: AskEntry?
    /// The question being answered, while the Analyst words it.
    private(set) var asking: String?
    /// The wording so far.
    private(set) var streaming: String?
    var errorMessage: String?

    private let api: any CreatorAPI
    private let engine: any TeamEngine
    private let history: AskHistory
    private let now: () -> Date
    private var task: Task<Void, Never>?

    init(
        subject: AskSubject, api: any CreatorAPI, engine: any TeamEngine,
        history: AskHistory, now: @escaping () -> Date = { .now }
    ) {
        self.subject = subject
        self.api = api
        self.engine = engine
        self.history = history
        self.now = now
        shown = history.entries(for: subject.historyKey).first
    }

    var availability: TeamAvailability { engine.availability }
    var usesSampleAnswers: Bool { engine.usesSampleAnswers }
    var isAsking: Bool { asking != nil }

    /// Up to three questions these numbers can answer, minus the one showing.
    var suggestions: [AskQuestion] {
        AskRules.suggestions(for: subject, now: now()).filter { $0.text != shown?.question }
    }

    /// Earlier questions about this video (or the channel), newest first.
    var earlier: [AskEntry] {
        history.entries(for: subject.historyKey).filter { $0.id != shown?.id }
    }

    var canAskDraft: Bool {
        !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !isAsking
    }

    // MARK: Asking

    func ask(_ question: AskQuestion) {
        answer(question.text, route: .question(question, asksWhy: false))
    }

    func askDraft() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !isAsking else { return }
        draft = ""
        answer(text, route: AskRouter.route(text, subject: subject, now: now()))
    }

    /// Shows an earlier answer instead.
    func show(_ entry: AskEntry) {
        guard !isAsking else { return }
        shown = entry
        Haptics.selection()
    }

    private func answer(_ question: String, route: AskRoute) {
        task?.cancel()
        asking = nil
        streaming = nil
        let subjectKey = subject.historyKey
        switch AskRouter.resolve(route, subject: subject, now: now()) {
        case .limit(let limit):
            record(question, AskAnswer.from(limit), for: subjectKey)
        case .facts(let facts):
            guard engine.availability.isReady else {
                record(question, AskAnswer.from(facts, wording: nil, author: .code), for: subjectKey)
                return
            }
            asking = question
            streaming = ""
            let author: AskAuthor = engine.usesSampleAnswers ? .sample : .analyst
            task = Task {
                var wording: AskWording?
                do {
                    for try await event in engine.phraseAnswer(AskRequest(question: question, facts: facts)) {
                        switch event {
                        case .partial(let text): streaming = text
                        case .completed(let checked): wording = checked
                        }
                    }
                } catch is CancellationError {
                    return
                } catch {
                    // The wording failed a check or the model couldn't answer:
                    // code's own sentence stands.
                    wording = nil
                }
                guard !Task.isCancelled else { return }
                asking = nil
                streaming = nil
                record(question, AskAnswer.from(facts, wording: wording, author: author), for: subjectKey)
            }
        }
    }

    private func record(_ question: String, _ answer: AskAnswer, for key: String) {
        let entry = AskEntry(question: question, askedAt: now(), answer: answer)
        history.record(entry, for: key)
        shown = entry
    }

    // MARK: Actions

    /// Keeps the answer in Channel Memory as a lesson, saying who worded it.
    func saveToMemory(_ entry: AskEntry) async {
        guard !entry.isSaved, !entry.answer.isLimit else { return }
        do {
            _ = try await api.createMemoryEntry(NewMemoryEntry(
                category: .lesson,
                text: entry.answer.memoryText(question: entry.question, subject: subject.memoryName),
                source: entry.answer.author == .code ? .you : .teammate(.analyst)
            ))
            history.markSaved(entry.id, for: subject.historyKey)
            if shown?.id == entry.id { shown?.isSaved = true }
            Haptics.success()
        } catch {
            errorMessage = ChannelMemoryModel.message(for: error)
            Haptics.error()
        }
    }

    /// The next step "Start an Idea": saved to Idea Lab, with where it came from.
    func saveIdea(_ title: String) async -> Bool {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        do {
            _ = try await api.createIdea(NewIdea(title: trimmed, notes: ideaNote))
            Haptics.success()
            return true
        } catch {
            errorMessage = ChannelMemoryModel.message(for: error)
            Haptics.error()
            return false
        }
    }

    var ideaNote: String {
        if let shown { return "Started from asking about \(subject.memoryName): \(shown.question)" }
        return "Started from asking about \(subject.memoryName)."
    }
}
