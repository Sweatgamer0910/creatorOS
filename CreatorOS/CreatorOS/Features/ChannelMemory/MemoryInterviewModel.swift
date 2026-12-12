//
//  MemoryInterviewModel.swift
//  CreatorOS
//
//  The five-question onboarding interview. Each answer becomes one Channel
//  Memory entry, written by "You", exactly as typed (trimmed). Nothing is
//  rewritten, summarized or added by the team.
//

import Foundation

@Observable
@MainActor
final class MemoryInterviewModel {

    struct Question: Identifiable {
        let id: Int
        let category: MemoryCategory
        let prompt: String
        /// A short hint about what makes a useful answer.
        let hint: String
        let placeholder: String
    }

    static let questions: [Question] = [
        Question(
            id: 0, category: .audience,
            prompt: "Who are your viewers?",
            hint: "Who they are, what they want from you, what they already know.",
            placeholder: "Small creators who film on a phone and edit at night…"
        ),
        Question(
            id: 1, category: .voice,
            prompt: "How do you talk?",
            hint: "Your tone on camera, words you use, words you'd never say.",
            placeholder: "Dry and self-aware. No hype words…"
        ),
        Question(
            id: 2, category: .format,
            prompt: "What's your format?",
            hint: "Length, structure, how you open and close.",
            placeholder: "8 to 12 minutes. Cold open on the result…"
        ),
        Question(
            id: 3, category: .avoid,
            prompt: "What do you never do?",
            hint: "Topics, styles or tricks the team should never suggest.",
            placeholder: "No clickbait faces. No sponsor reads up front…"
        ),
        Question(
            id: 4, category: .lesson,
            prompt: "A video you're proud of, and why?",
            hint: "What it was, and what made it work.",
            placeholder: "My studio tour, because I showed the real budget…"
        ),
    ]

    /// Which question is showing.
    private(set) var index = 0
    var answers: [String] = Array(repeating: "", count: questions.count)
    private(set) var isSaving = false
    var errorMessage: String?

    /// Answers already stored, so a retry after a partial failure never
    /// saves the same answer twice.
    private var savedIndices: Set<Int> = []
    private(set) var saved: [ChannelMemoryEntry] = []

    private let api: any CreatorAPI

    init(api: any CreatorAPI) {
        self.api = api
    }

    var question: Question { Self.questions[index] }
    var isFirst: Bool { index == 0 }
    var isLast: Bool { index == Self.questions.count - 1 }
    var progressLabel: String { "Question \(index + 1) of \(Self.questions.count)" }

    var currentAnswer: String {
        get { answers[index] }
        set { answers[index] = newValue }
    }

    var currentHasAnswer: Bool { !trimmed(answers[index]).isEmpty }
    var answeredCount: Int { answers.filter { !trimmed($0).isEmpty }.count }

    func next() {
        guard !isLast else { return }
        index += 1
    }

    func back() {
        guard !isFirst else { return }
        index -= 1
    }

    /// Saves every non-empty answer as an entry. Returns true when all of
    /// them are stored; on failure, what did save stays saved and a retry
    /// only sends the rest.
    func finish() async -> Bool {
        guard !isSaving else { return false }
        isSaving = true
        errorMessage = nil
        defer { isSaving = false }

        for (offset, answer) in answers.enumerated() where !savedIndices.contains(offset) {
            let text = trimmed(answer)
            guard !text.isEmpty else { continue }
            do {
                let entry = try await api.createMemoryEntry(
                    NewMemoryEntry(category: Self.questions[offset].category, text: text, source: .you)
                )
                savedIndices.insert(offset)
                saved.append(entry)
            } catch {
                errorMessage = ChannelMemoryModel.message(for: error)
                Haptics.error()
                return false
            }
        }
        Haptics.success()
        return true
    }

    private func trimmed(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
