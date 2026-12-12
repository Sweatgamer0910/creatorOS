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
