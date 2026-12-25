//
//  RoomOutline.swift
//  CreatorOS
//
//  The Video Room in outline (prompt 56), as pure rules so they're tested
//  without a screen:
//  - the room's six sections, each with a status read from real data
//    ("Accepted", "3 of 4 sections", "2 titles kept", "8 shots");
//  - which section belongs to the video's stage, so it opens in place;
//  - the one teammate waiting on the creator ("The Packager has 5 titles
//    for you");
//  - the room's next step (NextStep, the same rule as Home's hero);
//  - whether the activity has something new since the creator last looked.
//

import Foundation

/// A part of the room, in the order the room lists them.
nonisolated enum RoomSection: String, CaseIterable, Identifiable, Hashable, Sendable {
    case brief, script, packaging, shots, takes, notes

    var id: Self { self }

    var title: String {
        switch self {
        case .brief: "Brief"
        case .script: "Script"
        case .packaging: "Packaging"
        case .shots: "Shots"
        case .takes: "Takes"
        case .notes: "Notes"
        }
    }

    var systemImage: String {
        switch self {
        case .brief: "doc.plaintext"
        case .script: "doc.text"
        case .packaging: "textformat"
        case .shots: "list.bullet.rectangle"
        case .takes: "film.stack"
        case .notes: "tray.full"
        }
    }
}

nonisolated enum RoomOutline {

    // MARK: Statuses

    /// A section's status in a few words. `isDone` marks the two that can
    /// be finished: an accepted brief and a final script.
    struct Status: Hashable, Sendable {
        let text: String
        var isDone = false
    }

    /// What the room knows, for the statuses.
    struct Facts: Hashable, Sendable {
        let room: VideoRoom
        let script: Script?
        /// Takes on this iPhone for the room.
        let takeCount: Int
        /// Proposals still waiting for a decision.
        let proposals: [Contribution]
    }

    static func status(of section: RoomSection, _ facts: Facts) -> Status {
        let room = facts.room
        switch section {
        case .brief:
            if !room.brief.trimmed.isEmpty { return Status(text: "Accepted", isDone: true) }
            let waiting = facts.proposals.filter { $0.target == .brief }.count
            return Status(text: waiting > 0 ? "\(waiting) to review" : "Not yet")
        case .script:
            guard let script = facts.script else { return Status(text: "Not started") }
            switch FilmingBuffer.scriptMissing(script) {
            case nil:
                return Status(text: "Final", isDone: true)
            case .script:
                return Status(text: "Not written yet")
            default:
                let complete = ScriptSection.allCases.filter {
                    script[keyPath: $0.isComplete] && !script[keyPath: $0.text].trimmed.isEmpty
                }.count
                return Status(text: "\(complete) of \(ScriptSection.allCases.count) sections")
            }
        case .packaging:
            let kept = room.titleOptions.filter { !$0.trimmed.isEmpty }.count
            let hasThumbnail = !room.thumbnailBrief.trimmed.isEmpty
            switch (kept, hasThumbnail) {
            case (0, false): return Status(text: "No titles yet")
            case (0, true): return Status(text: "Thumbnail brief")
            case (_, false): return Status(text: count(kept, "title") + " kept")
            case (_, true): return Status(text: count(kept, "title") + " kept · thumbnail brief")
            }
        case .shots:
            let shots = room.shotList.filter { !$0.trimmed.isEmpty }.count
            return Status(text: shots == 0 ? "No shots yet" : count(shots, "shot"))
        case .takes:
            return Status(text: facts.takeCount == 0 ? "None yet" : count(facts.takeCount, "take"))
        case .notes:
            let notes = room.researchNotes.count
            return Status(text: notes == 0 ? "None yet" : count(notes, "note"))
        }
    }

    // MARK: The stage's section

    /// The section that belongs to where the video is, opened in place.
    /// Nil once it's published: nothing is left to work on.
    static func section(for stage: PipelineStatus, takeCount: Int) -> RoomSection? {
        switch stage {
        case .idea: .brief
        case .scripted: .script
        case .filming: takeCount > 0 ? .takes : .shots
        case .editing: .packaging
        case .published: nil
        }
    }

    // MARK: Waiting on the creator

    /// One teammate's proposals waiting for the creator.
    struct Waiting: Hashable, Sendable {
        let target: ContributionTarget
        let teammate: Teammate
        let count: Int

        /// "The Packager has 5 titles for you".
        var text: String {
            "The \(teammate.roleName) has \(Self.things(target, count)) for you"
        }

        private static func things(_ target: ContributionTarget, _ count: Int) -> String {
            let one = count == 1
            return switch target {
            case .brief: one ? "a brief" : "\(count) briefs"
            case .titleOptions: one ? "a title" : "\(count) titles"
            case .thumbnail: one ? "a thumbnail brief" : "\(count) thumbnail briefs"
            case .shotList: one ? "a shot list" : "\(count) shot lists"
            default: one ? "a proposal" : "\(count) proposals"
            }
        }
    }

    /// The decisions the room's line can open, in the room's order.
    static let decisionTargets: [ContributionTarget] = [.brief, .titleOptions, .thumbnail, .shotList]

    /// The section a decision belongs to.
    static func section(of target: ContributionTarget) -> RoomSection? {
        switch target {
        case .brief: .brief
        case .titleOptions, .thumbnail: .packaging
        case .shotList: .shots
        default: nil
        }
    }

    /// Who is waiting on the creator, if anyone: the current section's
    /// decision first, then the room's order. `proposals` are the ones
    /// still proposed (a skip waiting out its Undo already left).
    static func waiting(_ proposals: [Contribution], current: RoomSection?) -> Waiting? {
        let open = proposals.filter { $0.status == .proposed }
        let ordered = decisionTargets.filter { section(of: $0) == current }
            + decisionTargets.filter { section(of: $0) != current }
        for target in ordered {
            let matching = open.filter { $0.target == target }
            if let first = matching.first {
                return Waiting(target: target, teammate: first.author, count: matching.count)
            }
        }
        return nil
    }

    // MARK: The next step

    /// The room's video, for NextStep: its stage is the room's, its date
    /// the card's.
    static func video(room: VideoRoom, card: ContentItem?, script: Script?) -> NextStep.Video {
        NextStep.Video(
            id: card?.id ?? room.id, title: room.title, stage: room.stage, dueDate: card?.dueDate,
            updatedAt: [room.updatedAt, card?.updatedAt, script?.updatedAt].compactMap { $0 }.max() ?? room.updatedAt,
            item: card, room: room, script: script, idea: nil
        )
    }

    // MARK: Activity

    /// True when something happened after the creator last opened the
    /// activity (or they never have).
    static func hasNewActivity(latest: Date?, seen: Date?) -> Bool {
        guard let latest else { return false }
        guard let seen else { return true }
        return latest > seen
    }

    private static func count(_ n: Int, _ noun: String) -> String {
        "\(n) \(n == 1 ? noun : noun + "s")"
    }
}

/// When the creator last opened each room's activity. Kept on this
/// iPhone: it's only for the "new" dot.
nonisolated struct RoomActivitySeen {
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    private func key(_ roomID: VideoRoom.ID) -> String { "room.activitySeen.\(roomID)" }

    func seen(_ roomID: VideoRoom.ID) -> Date? {
        defaults.object(forKey: key(roomID)) as? Date
    }

    func markSeen(_ roomID: VideoRoom.ID, at date: Date) {
        defaults.set(date, forKey: key(roomID))
    }
}

private extension String {
    nonisolated var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
