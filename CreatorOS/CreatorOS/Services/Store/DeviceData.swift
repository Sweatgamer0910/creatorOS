//
//  DeviceData.swift
//  CreatorOS
//
//  What a signed-out creator has on this iPhone: sample data, seeded once
//  so the app isn't empty, and whatever they made themselves. When they
//  sign in, CreatorOS offers to upload what they made (never the samples).
//

import Foundation

@MainActor
enum DeviceData {

    private static let seededKey = "localStore.device.seeded"

    /// Fills the device store with sample data the first time the app runs.
    /// Sample records are marked, so they're never uploaded.
    static func seedIfNeeded(_ store: LocalStore, defaults: UserDefaults? = .standard) {
        if let defaults, defaults.bool(forKey: seededKey) { return }
        seed(store)
        defaults?.set(true, forKey: seededKey)
    }

    static func seed(_ store: LocalStore) {
        store.seedIfNeeded(SampleData.series, kind: .series, id: \.id)
        store.seedIfNeeded(SampleData.ideas, kind: .idea, id: \.id)
        store.seedIfNeeded(SampleData.scripts, kind: .script, id: \.id)
        store.seedIfNeeded(SampleData.pipeline, kind: .contentItem, id: \.id)
        store.seedIfNeeded(SampleData.rooms, kind: .room, id: \.id)
        store.seedIfNeeded(SampleData.contributions, kind: .contribution, id: \.id, parent: \.roomID)
        store.seedIfNeeded(SampleData.handoffs, kind: .handoff, id: \.id, parent: \.roomID)
        store.seedIfNeeded(SampleData.channelMemory, kind: .memory, id: \.id)
        store.commit()
    }

    // MARK: Upload on sign-in

    /// What the creator made on this iPhone, as the sign-in offer says it.
    struct Summary: Equatable {
        var ideas = 0
        var rooms = 0
        var notes = 0

        var isEmpty: Bool { ideas + rooms + notes == 0 }

        /// "2 ideas, 1 video room and 3 Channel Memory notes"
        var description: String {
            var parts: [String] = []
            if ideas > 0 { parts.append(ideas == 1 ? "1 idea" : "\(ideas) ideas") }
            if rooms > 0 { parts.append(rooms == 1 ? "1 video room" : "\(rooms) video rooms") }
            if notes > 0 { parts.append(notes == 1 ? "1 Channel Memory note" : "\(notes) Channel Memory notes") }
            return parts.formatted(.list(type: .and))
        }
    }

    /// Nil when there's nothing of the creator's own to upload.
    static func summary(of device: LocalStore) -> Summary? {
        let summary = Summary(
            ideas: madeHere(.idea, in: device).count,
            rooms: madeHere(.room, in: device).count,
            notes: madeHere(.memory, in: device).count
        )
        return summary.isEmpty ? nil : summary
    }

    /// Moves what the creator made into the account store, queued to
    /// upload, and takes it off the device store. Contributions and
    /// handoffs go with their room. Links to sample data (a sample series,
    /// a sample script) are dropped, because the account doesn't have them.
    static func upload(from device: LocalStore, to account: LocalStore) {
        let ideas = madeHere(.idea, in: device)
        let rooms = madeHere(.room, in: device)
        let notes = madeHere(.memory, in: device)
        let roomIDs = Set(rooms.map(\.recordID))
        let children = [RecordKind.contribution, .handoff].flatMap { kind in
            device.records(kind).filter { record in
                record.pending != .delete && record.parentID.map(roomIDs.contains) == true
            }
        }
        let uploadedIdeaIDs = Set(ideas.map(\.recordID))

        func exists(_ kind: RecordKind, _ id: Any?) -> Bool {
            guard let id = id as? String else { return false }
            return account.record(kind, id: id) != nil
        }

        for idea in ideas {
            account.insertForUpload(idea, payload: editing(idea.payload) { object in
                if !exists(.series, object["seriesId"]) {
                    object["seriesId"] = nil
                    object["episodeNumber"] = nil
                }
            })
        }
        for room in rooms {
            account.insertForUpload(room, payload: editing(room.payload) { object in
                if let ideaID = object["ideaId"] as? String, !uploadedIdeaIDs.contains(ideaID), !exists(.idea, ideaID) {
                    object["ideaId"] = nil
                }
                if !exists(.script, object["scriptId"]) { object["scriptId"] = nil }
                if !exists(.contentItem, object["contentItemId"]) { object["contentItemId"] = nil }
            })
        }
        for record in notes + children {
            account.insertForUpload(record, payload: record.payload)
        }
        account.commit()
        TakeLibrary.library(for: device.owner).moveTakes(for: roomIDs, to: .library(for: account.owner))
        device.remove(ideas + rooms + notes + children)
    }

    /// Records the creator made here: not samples, not deleted.
    private static func madeHere(_ kind: RecordKind, in store: LocalStore) -> [StoredRecord] {
        store.records(kind).filter { !$0.isSample && $0.pending != .delete }
    }

    private static func editing(_ payload: Data, _ change: (inout [String: Any]) -> Void) -> Data {
        guard var object = (try? JSONSerialization.jsonObject(with: payload)) as? [String: Any] else { return payload }
        change(&object)
        return (try? JSONSerialization.data(withJSONObject: object)) ?? payload
    }
}
