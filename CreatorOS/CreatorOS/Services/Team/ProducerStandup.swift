//
//  ProducerStandup.swift
//  CreatorOS
//
//  The Producer's daily standup on Home: what's due, what's stuck (a room
//  with no change in 7 days) and what the team drafted since the last
//  visit. Code builds every row from real data; the engine only phrases
//  them, and its wording is checked against the rows before it's shown.
//  With no engine, Home shows the same rows in code's own words.
//
//  No FoundationModels dependency: the mock engine uses this too.
//

import Foundation

// MARK: - Rows

/// Where a standup row goes when tapped.
nonisolated enum StandupDestination: Hashable, Sendable {
    case room(id: VideoRoom.ID, title: String)
    /// A due video whose idea has no room yet; the room screen offers one.
    case idea(Idea)
}

/// One standup line, built by code.
nonisolated struct StandupRow: Identifiable, Hashable, Sendable {
    enum Section: String, CaseIterable, Hashable, Sendable {
        case due, stuck, drafted

        var title: String {
            switch self {
            case .due: "Due"
            case .stuck: "Stuck"
            case .drafted: "Drafted since your last visit"
            }
        }

        var systemImage: String {
            switch self {
            case .due: "calendar"
            case .stuck: "pause.circle"
            case .drafted: "sparkles.rectangle.stack"
            }
        }
    }

    let id: String
    let section: Section
    let title: String
    /// The facts, in code's words: "Editing · Due in 5 days".
    let detail: String
    /// Nil only for a due video with neither a room nor an idea.
    let destination: StandupDestination?
    /// A due video past its date, so Home can show it in red.
    var isOverdue = false

    /// The line the Producer reads, and the source its wording is checked
    /// against.
    var fact: String { "\(section.title): \(title). \(detail)" }
}

nonisolated enum ProducerStandup {

    /// A room counts as stuck after this many days without a change.
    static let stuckAfterDays = 7

    static func rows(
        pipeline: [ContentItem],
        rooms: [VideoRoom],
        ideas: [Idea],
        contributions: [VideoRoom.ID: [Contribution]],
        handoffs: [VideoRoom.ID: [Handoff]],
        since lastVisit: Date,
        now: Date = .now
    ) -> [StandupRow] {
        due(pipeline: pipeline, rooms: rooms, ideas: ideas, now: now)
            + stuck(rooms: rooms, contributions: contributions, handoffs: handoffs, now: now)
            + drafted(rooms: rooms, contributions: contributions, since: lastVisit)
    }

    private static func due(pipeline: [ContentItem], rooms: [VideoRoom], ideas: [Idea], now: Date) -> [StandupRow] {
        ProducerSchedule.dueSoon(pipeline, now: now).map { item, due in
            let room = room(for: item, in: rooms)
            let destination: StandupDestination? = if let room {
                .room(id: room.id, title: room.title)
            } else if let idea = ideas.first(where: { $0.id == item.ideaId }) {
                .idea(idea)
            } else {
                nil
            }
            return StandupRow(
                id: "due-\(item.id)",
                section: .due,
                title: room?.title ?? item.title,
                detail: "\(item.status.label) · \(DueDate.relative(due, now: now))",
                destination: destination,
                isOverdue: DueDate.isOverdue(due, now: now)
            )
        }
    }

    private static func stuck(
        rooms: [VideoRoom],
        contributions: [VideoRoom.ID: [Contribution]],
        handoffs: [VideoRoom.ID: [Handoff]],
        now: Date
    ) -> [StandupRow] {
        rooms
            .filter { $0.stage != .published }
            .compactMap { room -> (Int, StandupRow)? in
                let changes = [room.updatedAt]
                    + (contributions[room.id] ?? []).map(\.createdAt)
                    + (handoffs[room.id] ?? []).map(\.createdAt)
                let lastChange = changes.max() ?? room.updatedAt
                let days = DueDate.days(until: now, from: lastChange)
                guard days >= stuckAfterDays else { return nil }
                return (days, StandupRow(
                    id: "stuck-\(room.id)",
                    section: .stuck,
                    title: room.title,
                    detail: "\(room.stage.label) · No change in \(days) days",
                    destination: .room(id: room.id, title: room.title)
                ))
            }
            .sorted { $0.0 > $1.0 }
            .map(\.1)
    }

    private static func drafted(
        rooms: [VideoRoom],
        contributions: [VideoRoom.ID: [Contribution]],
        since lastVisit: Date
    ) -> [StandupRow] {
        rooms
            .compactMap { room -> (Date, StandupRow)? in
                let fresh = (contributions[room.id] ?? [])
                    .filter { $0.status == .proposed && $0.createdAt > lastVisit }
                guard let newest = fresh.map(\.createdAt).max() else { return nil }
                let authors = Teammate.allCases.filter { teammate in fresh.contains { $0.author == teammate } }
                let who = authors.map(\.roleName).formatted(.list(type: .and))
                let count = fresh.count == 1 ? "1 proposal" : "\(fresh.count) proposals"
                return (newest, StandupRow(
                    id: "drafted-\(room.id)",
                    section: .drafted,
                    title: room.title,
                    detail: "\(who) · \(count) waiting for you",
                    destination: .room(id: room.id, title: room.title)
                ))
            }
            .sorted { $0.0 > $1.0 }
            .map(\.1)
    }

    /// The room for a pipeline card: linked directly, or through its idea.
    static func room(for item: ContentItem, in rooms: [VideoRoom]) -> VideoRoom? {
        rooms.first { $0.contentItemID == item.id }
            ?? item.ideaId.flatMap { ideaID in rooms.first { $0.ideaID == ideaID } }
    }
}

// MARK: - Phrasing

nonisolated struct StandupRequest: Hashable, Sendable {
    var rows: [StandupRow]
}

/// The Producer's wording, already checked by code.
nonisolated struct StandupPhrasing: Hashable, Sendable {
    /// One or two sentences above the rows. Labeled like any insight.
    var opening: String
    var kind: InsightKind
    var confidence: InsightConfidence
    var evidence: [String]
    /// A friendlier line for some rows, by row id. Rows without one keep
    /// code's words.
    var lines: [StandupRow.ID: String]
}

nonisolated enum StandupEvent: Hashable, Sendable {
    /// The opening so far, for streaming.
    case partial(opening: String)
    case completed(StandupPhrasing)
}

nonisolated enum StandupPrompt {

    static let levels = 0..<3

    /// How many rows the Producer reads at each level; the rest keep code's
    /// words.
    static func rowLimit(for level: Int) -> Int {
        switch level {
        case 0: 9
        case 1: 6
        default: 3
        }
    }

    static let instructions = """
        You are the Producer on a YouTube creator's team in CreatorOS. You are an AI teammate, not a person. \
        You keep videos moving. Write today's standup from the rows you're given.

        Rules:
        - opening: one or two short, calm sentences about the day. No greeting, no hype.
        - For some rows, write one short line in plain words. Use the row number exactly as given.
        - Use only what the rows say. Copy numbers and dates exactly. Never add a number, a deadline or a reason.
        - In evidence, quote the exact row lines the opening relies on, one per item.
        - kind: fact when the opening only restates rows; recommendation when it suggests what to do first. \
        confidence: high only when the rows directly show it.
        """

    static func build(_ request: StandupRequest, level: Int) -> TeamPrompt {
        let rows = Array(request.rows.prefix(rowLimit(for: level)))
        var lines = StandupRow.Section.allCases.map { section in
            "\(section.title): \(request.rows.filter { $0.section == section }.count)"
        }
        for (index, row) in rows.enumerated() {
            lines.append("Row \(index + 1). \(row.fact)")
        }
        let context = lines.joined(separator: "\n")
        return TeamPrompt(context: context, prompt: "\(context)\n\nJob: Write today's standup.")
    }
}

/// Code's checks on the Producer's wording.
nonisolated enum StandupHonesty {

    private static let numberWords = [
        "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8,
        "nine": 9, "ten": 10, "eleven": 11, "twelve": 12, "fourteen": 14, "thirty": 30,
    ]

    /// Spelled-out numbers as digits, so "three days left" is checked like
    /// "3 days left". ("One" is left alone: it's mostly "one room".)
    static func digits(_ text: String) -> String {
        text.split(separator: " ", omittingEmptySubsequences: false).map { word in
            let bare = word.lowercased().trimmingCharacters(in: .punctuationCharacters)
            return numberWords[bare].map(String.init) ?? String(word)
        }.joined(separator: " ")
    }

    /// Keeps a row's line only if it's short and every number in it comes
    /// from that row. A made-up row number is dropped.
    static func lines(
        for phrased: [(row: Int, text: String)],
        rows: [StandupRow]
    ) -> [StandupRow.ID: String] {
        var result: [StandupRow.ID: String] = [:]
        for line in phrased {
            let text = line.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard rows.indices.contains(line.row - 1), !text.isEmpty, text.count <= 160 else { continue }
            let row = rows[line.row - 1]
            let source = TeamHonesty.normalized(row.fact)
            guard TeamHonesty.unsupportedNumbers(in: digits(text), source: source).isEmpty else { continue }
            result[row.id] = text
        }
        return result
    }

    static func phrasing(
        opening: String,
        kind: InsightKind,
        confidence: InsightConfidence,
        evidence: [String],
        phrased: [(row: Int, text: String)],
        request: StandupRequest,
        prompt: TeamPrompt,
        level: Int
    ) -> StandupPhrasing {
        let opening = opening.trimmingCharacters(in: .whitespacesAndNewlines)
        // A standup restates or suggests; it never claims a pattern or guess
        // about the channel.
        let proposed: InsightKind = kind == .recommendation ? .recommendation : .fact
        let label = TeamHonesty.label(
            kind: proposed, confidence: confidence, evidence: evidence,
            body: digits(opening), sourceText: prompt.context
        )
        return StandupPhrasing(
            opening: opening,
            kind: label.kind,
            confidence: label.confidence,
            evidence: label.evidence,
            lines: lines(for: phrased, rows: Array(request.rows.prefix(StandupPrompt.rowLimit(for: level))))
        )
    }
}
