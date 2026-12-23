//
//  InsightProgressLog.swift
//  CreatorOS
//
//  What the creator has done with Growth's advice: Trying, Done or Not
//  for Me, with dates. Kept on this iPhone, one log per owner (this
//  iPhone signed out, or the account), like PublishLog. Signing out wipes
//  the account's log with the rest of its data.
//
//  It keeps a copy of each insight it marks, so "What you've tried" still
//  reads right after the server stops returning it.
//

import Foundation

@Observable
@MainActor
final class InsightProgressLog {

    enum Status: String, Codable, CaseIterable, Identifiable, Sendable {
        case trying, done, notForMe

        var id: Self { self }

        var label: String {
            switch self {
            case .trying: "Trying"
            case .done: "Done"
            case .notForMe: "Not for Me"
            }
        }

        var systemImage: String {
            switch self {
            case .trying: "arrow.triangle.2.circlepath"
            case .done: "checkmark.circle"
            case .notForMe: "xmark.circle"
            }
        }
    }

    struct Entry: Codable, Hashable, Identifiable, Sendable {
        var id: CoachInsight.ID { insight.id }
        let insight: CoachInsight
        var status: Status
        /// When the creator first marked it.
        let since: Date
        /// When it got its current status.
        var markedAt: Date

        /// "Done Dec 21", "Trying since Dec 14".
        var dateLine: String {
            let day = markedAt.formatted(.dateTime.month(.abbreviated).day())
            switch status {
            case .trying: return "Trying since \(day)"
            case .done, .notForMe: return "\(status.label) \(day)"
            }
        }
    }

    // MARK: One log per owner

    private static let device = InsightProgressLog(owner: .device)
    private static let account = InsightProgressLog(owner: .account)

    static func log(for owner: LocalStore.Owner) -> InsightProgressLog {
        switch owner {
        case .device: device
        case .account: account
        }
    }

    // MARK: State

    private(set) var entries: [CoachInsight.ID: Entry] = [:]

    private let defaults: UserDefaults
    private let key: String

    /// `defaults` only for tests.
    init(owner: LocalStore.Owner, defaults: UserDefaults = .standard) {
        self.defaults = defaults
        key = "growthProgress.\(owner.rawValue)"
        if let data = defaults.data(forKey: key),
           let stored = try? JSONDecoder().decode([Entry].self, from: data) {
            entries = Dictionary(stored.map { ($0.id, $0) }, uniquingKeysWith: { _, last in last })
        }
    }

    var marked: Set<CoachInsight.ID> { Set(entries.keys) }

    func status(of id: CoachInsight.ID) -> Status? { entries[id]?.status }

    /// Everything marked, most recently changed first.
    var tried: [Entry] {
        entries.values.sorted { $0.markedAt > $1.markedAt }
    }

    // MARK: Marking

    /// Marks an insight. The same status again changes nothing (its date
    /// stays); a new one keeps when it was first marked.
    func mark(_ insight: CoachInsight, as status: Status, now: Date = .now) {
        if var entry = entries[insight.id] {
            guard entry.status != status else { return }
            entry.status = status
            entry.markedAt = now
            entries[insight.id] = entry
        } else {
            entries[insight.id] = Entry(insight: insight, status: status, since: now, markedAt: now)
        }
        save()
    }

    /// Unmarks it: back to Try next.
    func clear(_ id: CoachInsight.ID) {
        guard entries.removeValue(forKey: id) != nil else { return }
        save()
    }

    /// Signing out: the account's progress goes with its data.
    func wipe() {
        entries = [:]
        defaults.removeObject(forKey: key)
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(Array(entries.values)) else { return }
        defaults.set(data, forKey: key)
    }
}
