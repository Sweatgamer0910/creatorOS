//
//  StoredRecord.swift
//  CreatorOS
//
//  What the local store keeps: one row per idea, script, series, pipeline
//  card, room, contribution, handoff or Channel Memory entry. The value
//  itself is the same Codable type the API uses (Models.swift), stored as
//  JSON, so the store never drifts from what the server sends. The other
//  fields are bookkeeping for sync.
//
//  The outgoing queue is the records whose `pending` is set, oldest first.
//  Several edits to one record before it syncs become one change.
//

import Foundation
import SwiftData

/// Which Models.swift type a record holds.
nonisolated enum RecordKind: String, CaseIterable, Codable, Sendable {
    case idea, series, script, contentItem, room, contribution, handoff, memory
}

nonisolated extension RecordKind {
    /// One link from a record of this kind to another record, by JSON key.
    struct Link: Sendable {
        let key: String
        let target: RecordKind
        /// False for a room's own contributions and handoffs, which can't
        /// exist without it.
        var isOptional = true
    }

    /// What this kind links to. When a local id becomes a server id, every
    /// link here follows it (LocalStore.replace).
    var links: [Link] {
        switch self {
        case .script: [Link(key: "ideaId", target: .idea)]
        case .contentItem: [Link(key: "ideaId", target: .idea), Link(key: "scriptId", target: .script)]
        case .room: [
            Link(key: "ideaId", target: .idea), Link(key: "scriptId", target: .script),
            Link(key: "contentItemId", target: .contentItem),
        ]
        case .contribution, .handoff: [Link(key: "roomId", target: .room, isOptional: false)]
        case .idea, .series, .memory: []
        }
    }

    /// Sync order: everything a kind links to has a lower rank.
    var syncRank: Int {
        switch self {
        case .series: 0
        case .idea, .memory: 1
        case .script: 2
        case .contentItem: 3
        case .room: 4
        case .contribution, .handoff: 5
        }
    }
}

/// The change a record is waiting to send.
nonisolated enum PendingChange: String, Codable, Sendable {
    case create, update, delete
}

@Model
final class StoredRecord {
    /// "kind:id", unique in the store.
    @Attribute(.unique) var key: String
    var kindRaw: String
    var recordID: String
    /// The room a contribution or handoff belongs to.
    var parentID: String?
    /// The JSON-encoded value.
    var payload: Data
    /// The server's `updatedAt` when it has one, or the time of the last
    /// local edit. Last write wins on this.
    var updatedAt: Date
    /// Seeded sample data (signed out), never offered for upload.
    var isSample: Bool
    var pendingRaw: String?
    var pendingSince: Date?
    /// Goes up on every local edit, so a sync can tell whether the record
    /// changed while its request was in flight.
    var localVersion: Int
    /// Why the last attempt to send this change failed, if the server
    /// refused it (not for being offline).
    var syncError: String?

    init(kind: RecordKind, id: String, parentID: String?, payload: Data, updatedAt: Date, isSample: Bool) {
        key = Self.key(kind, id)
        kindRaw = kind.rawValue
        recordID = id
        self.parentID = parentID
        self.payload = payload
        self.updatedAt = updatedAt
        self.isSample = isSample
        localVersion = 0
    }

    var kind: RecordKind { RecordKind(rawValue: kindRaw) ?? .idea }

    var pending: PendingChange? {
        get { pendingRaw.flatMap(PendingChange.init(rawValue:)) }
        set {
            pendingRaw = newValue?.rawValue
            pendingSince = newValue == nil ? nil : (pendingSince ?? .now)
            if newValue == nil { syncError = nil }
        }
    }

    static func key(_ kind: RecordKind, _ id: String) -> String {
        "\(kind.rawValue):\(id)"
    }
}
