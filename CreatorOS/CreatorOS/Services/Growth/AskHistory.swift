//
//  AskHistory.swift
//  CreatorOS
//
//  "Ask about this": the answers, and the last ten questions asked about
//  each video (and the channel), kept on this iPhone. One log per owner
//  (this iPhone signed out, or the account), like InsightProgressLog.
//  Signing out wipes the account's log with the rest of its data.
//

import Foundation

/// Who worded an answer, so the card can say so.
nonisolated enum AskAuthor: String, Codable, Sendable {
    /// The on-device model, checked by AskHonesty.
    case analyst
    /// Sample wording from the mock engine.
    case sample
    /// Code's own sentence (no Apple Intelligence, or the wording failed a check).
    case code
}

/// One answer card, as shown and as kept.
nonisolated struct AskAnswer: Codable, Hashable, Sendable {
    let text: String
    let kind: InsightKind
    let confidence: InsightConfidence
    let evidence: [String]
    let author: AskAuthor
    let nextStep: AskNextStep?
    /// Set when the numbers couldn't answer: why, and what would.
    let limit: AskLimit?

    var isLimit: Bool { limit != nil }

    static func from(_ facts: AskFacts, wording: AskWording?, author: AskAuthor) -> AskAnswer {
        AskAnswer(
            text: wording?.text ?? facts.plainAnswer,
            kind: wording?.kind ?? facts.kind,
            confidence: wording?.confidence ?? facts.confidence,
            evidence: facts.evidence,
            author: wording == nil ? .code : author,
            nextStep: facts.nextStep,
            limit: nil
        )
    }

    static func from(_ limit: AskLimit) -> AskAnswer {
        AskAnswer(
            text: limit.reason, kind: .fact, confidence: .high, evidence: [],
            author: .code, nextStep: nil, limit: limit
        )
    }

    /// What goes into Channel Memory. A hypothesis keeps saying so there.
    func memoryText(question: String, subject: String) -> String {
        let answer = kind == .hypothesis ? "\(text) (A hypothesis, not proven.)" : text
        return "Asked about \(subject): \(question) \(answer)"
    }
}

nonisolated struct AskEntry: Codable, Hashable, Identifiable, Sendable {
    let id: UUID
    let question: String
    let askedAt: Date
    let answer: AskAnswer
    var isSaved: Bool

    init(id: UUID = UUID(), question: String, askedAt: Date, answer: AskAnswer, isSaved: Bool = false) {
        self.id = id
        self.question = question
        self.askedAt = askedAt
        self.answer = answer
        self.isSaved = isSaved
    }
}

@Observable
@MainActor
final class AskHistory {

    /// Questions kept per video (and for the channel).
    static let limit = 10

    private static let device = AskHistory(owner: .device)
    private static let account = AskHistory(owner: .account)

    static func history(for owner: LocalStore.Owner) -> AskHistory {
        switch owner {
        case .device: device
        case .account: account
        }
    }

    /// Newest first, per subject key.
    private(set) var entries: [String: [AskEntry]] = [:]

    private let defaults: UserDefaults
    private let key: String

    /// `defaults` only for tests.
    init(owner: LocalStore.Owner, defaults: UserDefaults = .standard) {
        self.defaults = defaults
        key = "askHistory.\(owner.rawValue)"
        if let data = defaults.data(forKey: key),
           let stored = try? JSONDecoder().decode([String: [AskEntry]].self, from: data) {
            entries = stored
        }
    }

    func entries(for subject: String) -> [AskEntry] { entries[subject] ?? [] }

    /// Adds a question at the top and keeps the newest ten.
    func record(_ entry: AskEntry, for subject: String) {
        entries[subject] = Array(([entry] + entries(for: subject)).prefix(Self.limit))
        save()
    }

    func markSaved(_ id: AskEntry.ID, for subject: String) {
        guard var list = entries[subject], let index = list.firstIndex(where: { $0.id == id }) else { return }
        list[index].isSaved = true
        entries[subject] = list
        save()
    }

    /// Signing out, or deleting this iPhone's data.
    func wipe() {
        entries = [:]
        defaults.removeObject(forKey: key)
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(entries) else { return }
        defaults.set(data, forKey: key)
    }
}
