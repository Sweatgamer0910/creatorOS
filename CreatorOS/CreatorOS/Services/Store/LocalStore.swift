//
//  LocalStore.swift
//  CreatorOS
//
//  The on-device copy of the creator's work, in SwiftData. There are two:
//
//  - `device`: what a signed-out creator makes. Kept across launches, and
//    seeded once with sample data (marked as such) so the app isn't empty.
//  - `account`: a cache of the signed-in account, plus edits waiting to
//    sync. Wiped on sign-out and account deletion.
//
//  Screens never touch this directly; CachedCreatorAPI reads and writes it.
//  Views only watch `revision` (reload when it changes) and `isPending`
//  (the "Waiting to sync" marker).
//

import Foundation
import Observation
import SwiftData

@Observable
@MainActor
final class LocalStore {

    enum Owner: String, Sendable {
        case device, account
    }

    let owner: Owner
    /// Goes up whenever stored data changes, so open screens reload.
    private(set) var revision = 0
    /// "kind:id" of every record waiting to sync.
    private(set) var pendingKeys: Set<String> = []

    @ObservationIgnored private let container: ModelContainer
    @ObservationIgnored private let defaults: UserDefaults?
    @ObservationIgnored private var pulledAt: [RecordKind: Date] = [:]
    /// Local ids that the server has replaced, for screens still holding
    /// the old one (an open editor, say).
    @ObservationIgnored private var replacedIDs: [String: String] = [:]

    private var context: ModelContext { container.mainContext }

    // MARK: The two stores

    static let device = LocalStore(owner: .device, location: .onDisk)
    static let account = LocalStore(owner: .account, location: .onDisk)

    enum Location {
        case onDisk
        /// A file at this URL (tests that check data survives a relaunch).
        case file(URL)
        /// Nothing written to disk (tests).
        case inMemory
    }

    init(owner: Owner, location: Location) {
        self.owner = owner
        switch location {
        case .onDisk:
            container = Self.makeContainer(url: Self.defaultURL(for: owner))
            defaults = .standard
        case .file(let url):
            container = Self.makeContainer(url: url)
            defaults = nil
        case .inMemory:
            container = Self.makeInMemoryContainer()
            defaults = nil
        }
        loadPulledDates()
        displayName = defaults?.string(forKey: displayNameKey)
        profile = (defaults?.data(forKey: profileKey)).flatMap { try? JSONDecoder().decode(AccountProfile.self, from: $0) }
        refreshPendingKeys()
    }

    private static func defaultURL(for owner: Owner) -> URL {
        URL.applicationSupportDirectory.appending(path: "LocalStore-\(owner.rawValue).store")
    }

    /// A store that can't be opened (for example after a format change) is
    /// rebuilt: it's a cache of the server, or sample data. If even that
    /// fails, the app runs on memory for this launch rather than crashing.
    private static func makeContainer(url: URL) -> ModelContainer {
        try? FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        let configuration = ModelConfiguration(url: url)
        if let container = try? ModelContainer(for: StoredRecord.self, configurations: configuration) {
            return container
        }
        for suffix in ["", "-shm", "-wal"] {
            try? FileManager.default.removeItem(at: URL(filePath: url.path() + suffix))
        }
        if let container = try? ModelContainer(for: StoredRecord.self, configurations: configuration) {
            return container
        }
        return makeInMemoryContainer()
    }

    private static func makeInMemoryContainer() -> ModelContainer {
        let configuration = ModelConfiguration(UUID().uuidString, isStoredInMemoryOnly: true)
        // In-memory containers don't touch the disk and can't fail to open.
        return try! ModelContainer(for: StoredRecord.self, configurations: configuration)
    }

    // MARK: Reading

    /// Every live value of a kind (pending deletes are hidden).
    func values<Value: Decodable>(_ kind: RecordKind, as type: Value.Type, parent: String? = nil) -> [Value] {
        records(kind, parent: parent)
            .filter { $0.pending != .delete }
            .compactMap { decode(Value.self, from: $0.payload) }
    }

    func value<Value: Decodable>(_ kind: RecordKind, id: String, as type: Value.Type) -> Value? {
        guard let record = record(kind, id: id), record.pending != .delete else { return nil }
        return decode(Value.self, from: record.payload)
    }

    func record(_ kind: RecordKind, id: String) -> StoredRecord? {
        let key = StoredRecord.key(kind, resolve(id))
        var descriptor = FetchDescriptor<StoredRecord>(predicate: #Predicate { $0.key == key })
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    func records(_ kind: RecordKind, parent: String? = nil) -> [StoredRecord] {
        let raw = kind.rawValue
        let all = (try? context.fetch(FetchDescriptor<StoredRecord>(predicate: #Predicate { $0.kindRaw == raw }))) ?? []
        guard let parent else { return all }
        let resolved = resolve(parent)
        return all.filter { $0.parentID == resolved }
    }

    /// The id the server gave a record created here, if it has one now.
    func resolve(_ id: String) -> String {
        replacedIDs[id] ?? id
    }

    /// Whether a record has changes the server hasn't got yet. Always false
    /// on the device store: there's nowhere for it to sync to.
    func isPending(_ kind: RecordKind, id: String) -> Bool {
        owner == .account && pendingKeys.contains(StoredRecord.key(kind, resolve(id)))
    }

    /// The outgoing queue: everything waiting to sync. Parents come before
    /// the records that link to them (ideas, then scripts, then cards,
    /// then rooms, then a room's contributions and handoffs), so a new
    /// parent has its server id before a child sends the link. Within a
    /// kind, the oldest change goes first.
    func pendingRecords() -> [StoredRecord] {
        let all = (try? context.fetch(FetchDescriptor<StoredRecord>(predicate: #Predicate { $0.pendingRaw != nil }))) ?? []
        return all.sorted {
            if $0.kind.syncRank != $1.kind.syncRank { return $0.kind.syncRank < $1.kind.syncRank }
            return ($0.pendingSince ?? .distantPast) < ($1.pendingSince ?? .distantPast)
        }
    }

    var isEmpty: Bool {
        ((try? context.fetchCount(FetchDescriptor<StoredRecord>())) ?? 0) == 0
    }

    // MARK: Local edits

    /// Saves a value the creator just made or changed, and queues it.
    func saveLocal<Value: Encodable>(
        _ value: Value, kind: RecordKind, id: String, parent: String? = nil, isNew: Bool
    ) {
        let data = encode(value)
        if let record = record(kind, id: id) {
            record.payload = data
            record.parentID = parent ?? record.parentID
            record.updatedAt = .now
            record.localVersion += 1
            record.syncError = nil
            // A record not yet on the server stays a create.
            if record.pending != .create {
                record.pending = .update
            }
        } else {
            let record = StoredRecord(
                kind: kind, id: id, parentID: parent, payload: data, updatedAt: .now, isSample: false
            )
            record.pending = isNew ? .create : .update
            context.insert(record)
        }
        didChange()
    }

    /// Deletes locally. A record the server never saw just disappears;
    /// otherwise it's hidden and its delete is queued.
    func deleteLocal(_ kind: RecordKind, id: String) {
        guard let record = record(kind, id: id) else { return }
        if record.pending == .create {
            context.delete(record)
        } else {
            record.pending = .delete
            record.localVersion += 1
            record.updatedAt = .now
        }
        didChange()
    }

    /// Removes records outright, without queueing anything (a room's
    /// contributions go with the room; the server deletes them too).
    func removeWithoutSync(_ kind: RecordKind, parent: String) {
        for record in records(kind, parent: parent) {
            context.delete(record)
        }
        didChange()
    }

    // MARK: From the server

    /// Stores what the server sent, last write wins:
    /// - new on the server: added;
    /// - not changed here: replaced by the server's version;
    /// - changed here and not yet sent: kept, unless the server's copy is
    ///   newer than the local edit, in which case the server's wins and the
    ///   local change is dropped from the queue;
    /// - gone from the server and not changed here: removed.
    /// `parent` limits the "gone" check to one room's records.
    /// Returns whether anything changed.
    @discardableResult
    func merge<Value: Codable>(
        _ remote: [Value],
        kind: RecordKind,
        id: (Value) -> String,
        updatedAt: (Value) -> Date?,
        parent: (Value) -> String? = { _ in nil },
        scope: String? = nil
    ) -> Bool {
        var changed = false
        var seen: Set<String> = []
        let existing = Dictionary(
            records(kind, parent: scope).map { ($0.recordID, $0) },
            uniquingKeysWith: { first, _ in first }
        )

        for value in remote {
            let valueID = id(value)
            seen.insert(valueID)
            let data = encode(value)
            let serverTime = updatedAt(value)

            guard let record = existing[valueID] ?? record(kind, id: valueID) else {
                context.insert(StoredRecord(
                    kind: kind, id: valueID, parentID: parent(value),
                    payload: data, updatedAt: serverTime ?? .now, isSample: false
                ))
                changed = true
                continue
            }

            if record.pending != nil {
                // Changed here too. The newer write wins; without a server
                // time, the unsent local edit is the newer one.
                guard let serverTime, serverTime > record.updatedAt else { continue }
            }
            if record.payload != data || record.pending != nil {
                record.payload = data
                record.parentID = parent(value) ?? record.parentID
                record.updatedAt = serverTime ?? record.updatedAt
                record.pending = nil
                changed = true
            }
        }

        for (recordID, record) in existing where !seen.contains(recordID) && record.pending == nil && !record.isSample {
            if kind == .room {
                // Deleted on another device: its takes on this one go too.
                TakeLibrary.library(for: owner).deleteTakes(for: recordID)
            }
            context.delete(record)
            changed = true
        }

        if changed { didChange() }
        return changed
    }

    /// The server accepted a queued change. `localVersion` is the record's
    /// version when it was sent: if the creator edited it again meanwhile,
    /// that newer edit stays queued.
    func markSynced<Value: Encodable>(
        _ record: StoredRecord, as value: Value, newID: String?, updatedAt: Date?, sentVersion: Int
    ) {
        if let newID, newID != record.recordID {
            replace(record, id: newID)
        }
        if record.localVersion == sentVersion {
            record.payload = encode(value)
            record.updatedAt = updatedAt ?? record.updatedAt
            record.pending = nil
        } else if record.pending == .create {
            // It exists on the server now; what's left to send is the edit.
            record.pending = .update
        }
        didChange()
    }

    /// The server created this record: take its id now, so a failure on
    /// the follow-up request retries an update, never a second create.
    func markCreated(_ record: StoredRecord, newID: String) {
        replace(record, id: newID)
        if record.pending == .create {
            record.pending = .update
        }
        didChange()
    }

    /// The server needs nothing for this change (nothing to send).
    func clearPending(_ record: StoredRecord) {
        record.pending = nil
        didChange()
    }

    func markDeleteSynced(_ record: StoredRecord) {
        context.delete(record)
        didChange()
    }

    /// The server refused this change (it's invalid, not offline). It stays
    /// queued, with the reason, until the creator edits it again.
    func markFailed(_ record: StoredRecord, reason: String) {
        record.syncError = reason
        try? context.save()
    }

    /// Gives a record created here the id the server assigned, and points
    /// everything that referred to it at the new id.
    private func replace(_ record: StoredRecord, id newID: String) {
        let oldID = record.recordID
        replacedIDs[oldID] = newID
        if record.kind == .room {
            TakeLibrary.library(for: owner).roomIDChanged(from: oldID, to: newID)
        }
        record.recordID = newID
        record.key = StoredRecord.key(record.kind, newID)
        record.payload = rewriting(record.payload, keys: ["id"], from: oldID, to: newID)

        // Everything that links to this kind, by JSON key.
        let references = RecordKind.allCases.flatMap { kind in
            kind.links.filter { $0.target == record.kind }.map { (kind, $0.key) }
        }
        for (kind, field) in references {
            for other in records(kind) {
                other.payload = rewriting(other.payload, keys: [field], from: oldID, to: newID)
                if other.parentID == oldID { other.parentID = newID }
            }
        }
    }

    // MARK: Links

    /// Checks a queued record's links just before it's sent. A link to
    /// something made here that has since synced takes the server's id; a
    /// link to something made here that no longer exists (deleted before
    /// it synced) is dropped. Returns false while a link still points at a
    /// record that hasn't reached the server: that record goes first, and
    /// this one waits for the next pass.
    func prepareLinks(of record: StoredRecord) -> Bool {
        guard var object = (try? JSONSerialization.jsonObject(with: record.payload)) as? [String: Any] else { return true }
        var isReady = true
        var touched = false
        for link in record.kind.links {
            guard let id = object[link.key] as? String, Self.isLocalID(id) else { continue }
            let resolved = resolve(id)
            if resolved != id {
                object[link.key] = resolved
                touched = true
            }
            guard Self.isLocalID(resolved) else { continue }
            if self.record(link.target, id: resolved) != nil {
                isReady = false
            } else if link.isOptional {
                object[link.key] = NSNull()
                touched = true
            } else {
                isReady = false
            }
        }
        if touched, let data = try? JSONSerialization.data(withJSONObject: object) {
            record.payload = data
            try? context.save()
        }
        return isReady
    }

    /// A value with its id and links moved to the server's ids, for a
    /// screen that saves something it loaded before that record synced.
    func resolvingIDs<Value: Codable>(_ value: Value, kind: RecordKind) -> Value {
        let data = encode(value)
        guard var object = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return value }
        var touched = false
        for key in ["id"] + kind.links.map(\.key) {
            if let id = object[key] as? String, resolve(id) != id {
                object[key] = resolve(id)
                touched = true
            }
        }
        guard touched, let rewritten = try? JSONSerialization.data(withJSONObject: object) else { return value }
        return decode(Value.self, from: rewritten) ?? value
    }

    /// Ids made on this iPhone (CachedCreatorAPI.newLocalID).
    nonisolated static func isLocalID(_ id: String) -> Bool { id.hasPrefix("local-") }

    private func rewriting(_ payload: Data, keys: [String], from old: String, to new: String) -> Data {
        guard var object = (try? JSONSerialization.jsonObject(with: payload)) as? [String: Any] else { return payload }
        var touched = false
        for key in keys where object[key] as? String == old {
            object[key] = new
            touched = true
        }
        guard touched, let data = try? JSONSerialization.data(withJSONObject: object) else { return payload }
        return data
    }

    // MARK: Pull bookkeeping

    func hasPulled(_ kind: RecordKind) -> Bool { pulledAt[kind] != nil }

    func lastPulled(_ kind: RecordKind) -> Date? { pulledAt[kind] }

    func markPulled(_ kind: RecordKind, at date: Date = .now) {
        pulledAt[kind] = date
        defaults?.set(date, forKey: pulledKey(kind))
    }

    private func pulledKey(_ kind: RecordKind) -> String { "localStore.\(owner.rawValue).pulled.\(kind.rawValue)" }

    private func loadPulledDates() {
        guard let defaults else { return }
        for kind in RecordKind.allCases {
            if let date = defaults.object(forKey: pulledKey(kind)) as? Date {
                pulledAt[kind] = date
            }
        }
    }

    // MARK: Who it belongs to

    /// The account holder's name from GET /me, for Home's greeting. Kept
    /// with the store, so wiping it (signing out) forgets the name too.
    private(set) var displayName: String?

    private var displayNameKey: String { "localStore.\(owner.rawValue).displayName" }

    /// The account's profile from GET /me (Settings). Kept and wiped
    /// with the store, like the name.
    private(set) var profile: AccountProfile?

    private var profileKey: String { "localStore.\(owner.rawValue).profile" }

    func setProfile(_ profile: AccountProfile?) {
        self.profile = profile
        if let profile, let data = try? JSONEncoder().encode(profile) {
            defaults?.set(data, forKey: profileKey)
        } else {
            defaults?.removeObject(forKey: profileKey)
        }
        setDisplayName(profile?.name)
    }

    func setDisplayName(_ name: String?) {
        let trimmed = name?.trimmingCharacters(in: .whitespacesAndNewlines)
        displayName = trimmed?.isEmpty == false ? trimmed : nil
        if let displayName {
            defaults?.set(displayName, forKey: displayNameKey)
        } else {
            defaults?.removeObject(forKey: displayNameKey)
        }
    }

    // MARK: Seeding and wiping

    /// Fills an empty device store with sample data, once.
    func seedIfNeeded<Value: Encodable>(_ values: [Value], kind: RecordKind, id: (Value) -> String, parent: (Value) -> String? = { _ in nil }) {
        for value in values where record(kind, id: id(value)) == nil {
            context.insert(StoredRecord(
                kind: kind, id: id(value), parentID: parent(value),
                payload: encode(value), updatedAt: .now, isSample: true
            ))
        }
    }

    /// Everything goes: records, queue, pull dates and the name.
    func wipe() {
        try? context.delete(model: StoredRecord.self)
        pulledAt = [:]
        replacedIDs = [:]
        for kind in RecordKind.allCases {
            defaults?.removeObject(forKey: pulledKey(kind))
        }
        setProfile(nil)
        didChange()
    }

    /// Takes records out of this store (after they were copied elsewhere).
    func remove(_ records: [StoredRecord]) {
        for record in records {
            context.delete(record)
        }
        didChange()
    }

    /// Inserts a copy of a record from another store, queued as a create.
    func insertForUpload(_ record: StoredRecord, payload: Data) {
        let copy = StoredRecord(
            kind: record.kind, id: record.recordID, parentID: record.parentID,
            payload: payload, updatedAt: record.updatedAt, isSample: false
        )
        copy.pending = .create
        context.insert(copy)
    }

    func commit() {
        didChange()
    }

    // MARK: Plumbing

    private func didChange() {
        try? context.save()
        refreshPendingKeys()
        revision += 1
    }

    private func refreshPendingKeys() {
        let keys = Set(pendingRecords().map(\.key))
        if keys != pendingKeys { pendingKeys = keys }
    }

    private func encode<Value: Encodable>(_ value: Value) -> Data {
        (try? Self.encoder.encode(value)) ?? Data()
    }

    func decodePayload<Value: Decodable>(_ type: Value.Type, _ data: Data) -> Value? {
        decode(type, from: data)
    }

    private func decode<Value: Decodable>(_ type: Value.Type, from data: Data) -> Value? {
        try? Self.decoder.decode(type, from: data)
    }

    /// Dates as seconds, exactly: the store never leaves the device.
    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        return encoder
    }()

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return decoder
    }()
}
