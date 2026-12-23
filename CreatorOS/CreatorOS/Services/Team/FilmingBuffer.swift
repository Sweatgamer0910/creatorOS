//
//  FilmingBuffer.swift
//  CreatorOS
//
//  The Producer's filming buffer: how many videos are ready to film against
//  the creator's own target. Code counts everything; there's no model call
//  and no score. A video is ready to film when its room hasn't moved past
//  Filming, its script has text with every written section marked complete
//  (final), and its room has a shot list.
//
//  The nudge is gentle on purpose: it names the closest video and what it
//  needs, and says nothing about the past. No streaks, no guilt.
//

import Foundation

/// Where the creator's target is kept (this iPhone).
nonisolated enum FilmingBufferTarget {
    static let key = "filmingBufferTarget"
}

nonisolated enum FilmingBuffer {

    /// Stages that still need filming.
    static let unfilmedStages: Set<PipelineStatus> = [.idea, .scripted, .filming]

    /// What a video still needs before it's ready to film.
    enum Missing: Hashable, Sendable {
        case script
        /// Sections with text that aren't marked complete yet.
        case sectionsNotFinal([ScriptSection])
        case shotList

        var phrase: String {
            switch self {
            case .script: "a script"
            case .sectionsNotFinal(let sections):
                "the \(sections.map(\.title).formatted(.list(type: .and))) marked final"
            case .shotList: "a shot list"
            }
        }
    }

    struct Entry: Identifiable, Hashable, Sendable {
        var id: VideoRoom.ID { roomID }
        let roomID: VideoRoom.ID
        let title: String
        let missing: [Missing]

        var destination: StandupDestination { .room(id: roomID, title: title) }
        /// "Needs a shot list and the Outro marked final"
        var needs: String { "Needs \(missing.map(\.phrase).formatted(.list(type: .and)))" }
    }

    struct Status: Hashable, Sendable {
        let ready: [Entry]
        /// Unfilmed videos that aren't ready, closest to ready first.
        let almost: [Entry]
        let target: Int

        var readyCount: Int { ready.count }
        var isBelowTarget: Bool { readyCount < target }
        var closest: Entry? { almost.first }
    }

    // MARK: Counting

    static func status(rooms: [VideoRoom], scripts: [Script], target: Int) -> Status {
        var ready: [Entry] = []
        var almost: [Entry] = []
        for room in rooms where unfilmedStages.contains(room.stage) {
            let missing = missing(for: room, script: script(for: room, in: scripts))
            let entry = Entry(roomID: room.id, title: room.title, missing: missing)
            if missing.isEmpty { ready.append(entry) } else { almost.append(entry) }
        }
        // Closest first: fewer things missing, then a script before none,
        // then the most recently touched.
        let order = Dictionary(uniqueKeysWithValues: rooms.map { ($0.id, $0.updatedAt) })
        almost.sort { a, b in
            if a.missing.count != b.missing.count { return a.missing.count < b.missing.count }
            let aNoScript = a.missing.contains(.script), bNoScript = b.missing.contains(.script)
            if aNoScript != bNoScript { return !aNoScript }
            return (order[a.roomID] ?? .distantPast) > (order[b.roomID] ?? .distantPast)
        }
        ready.sort { (order[$0.roomID] ?? .distantPast) > (order[$1.roomID] ?? .distantPast) }
        return Status(ready: ready, almost: almost, target: max(1, target))
    }

    /// The script a room films: linked directly, or written for its idea.
    static func script(for room: VideoRoom, in scripts: [Script]) -> Script? {
        if let id = room.scriptID, let linked = scripts.first(where: { $0.id == id }) { return linked }
        guard let ideaID = room.ideaID else { return nil }
        return scripts.first { $0.ideaId == ideaID }
    }

    static func missing(for room: VideoRoom, script: Script?) -> [Missing] {
        var missing: [Missing] = []
        if let scriptMissing = scriptMissing(script) { missing.append(scriptMissing) }
        if !hasShotList(room) { missing.append(.shotList) }
        return missing
    }

    /// What the script still needs to count as final: nil when it has text
    /// and every written section is marked complete. Home's next step
    /// (NextStep) uses the same rule, so the two never disagree.
    static func scriptMissing(_ script: Script?) -> Missing? {
        guard let script else { return .script }
        let written = ScriptSection.allCases.filter {
            !script[keyPath: $0.text].trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        if written.isEmpty { return .script }
        let open = written.filter { !script[keyPath: $0.isComplete] }
        return open.isEmpty ? nil : .sectionsNotFinal(open)
    }

    static func hasShotList(_ room: VideoRoom) -> Bool {
        room.shotList.contains { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    // MARK: The Producer's nudge

    /// One gentle line when the buffer is under target, in code's words.
    /// Nil at or above target. It points forward only: what finishing the
    /// closest video would bring the count to.
    static func nudge(for status: Status) -> String? {
        guard status.isBelowTarget else { return nil }
        guard let closest = status.closest else {
            return "When a script is marked final and its room has a shot list, the video counts here."
        }
        return "Finishing \u{201C}\(closest.title)\u{201D} would bring you to \(status.readyCount + 1) of \(status.target)."
    }
}
